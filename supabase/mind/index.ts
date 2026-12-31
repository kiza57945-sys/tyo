// Mind: دردشة مع مسار تفكير + توليد صور + "تدريب" (معرفة المستخدم + تعليمات) — لكل جهاز owner خاص به.
import { createClient } from "npm:@supabase/supabase-js@2";
import { zipSync, strToU8 } from "npm:fflate@0.8.2";

const url = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const json = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { "Content-Type": "application/json" } });
const NZ = "https://api.nezuko-wa.web.id/api/ai/";
const tmo = (ms = 85_000) => AbortSignal.timeout(ms);
const OVH = "https://oai.endpoints.kepler.ai.cloud.ovh.net/v1";
const LIM = { chat: 40, image: 8, items: 6000 };

type Hit = { title: string; url: string; snippet: string };
const strip = (s: string) => s.replace(/<[^>]+>/g, "").replace(/&amp;/g, "&").replace(/&quot;/g, '"').replace(/&#x27;|&#39;/g, "'").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/\s+/g, " ").trim();

async function bing(q: string): Promise<Hit[]> {
  const r = await fetch("https://www.bing.com/search?q=" + encodeURIComponent(q) + "&setlang=ar&cc=eg", {
    headers: { "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36", "Accept-Language": "ar,en;q=0.8" }, signal: AbortSignal.timeout(9000),
  });
  if (!r.ok) throw new Error("bing " + r.status);
  const html = await r.text();
  const out: Hit[] = [];
  const re = /<h2[^>]*>\s*<a[^>]*href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/g;
  let m: RegExpExecArray | null;
  while ((m = re.exec(html)) && out.length < 5) {
    let u = m[1].replace(/&amp;/g, "&");
    const e = u.match(/[?&]u=a1([A-Za-z0-9_-]+)/);
    if (e) { try { u = atob(e[1].replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(e[1].length / 4) * 4, "=")); } catch { continue; } }
    if (!/^https?:/.test(u) || /(^https?:\/\/[^/]*(bing|microsoft)\.com)/.test(u)) continue;
    const title = strip(m[2]).slice(0, 120);
    if (!title) continue;
    const p = html.slice(re.lastIndex, re.lastIndex + 2500).match(/<p[^>]*>([\s\S]*?)<\/p>/);
    out.push({ title, url: u, snippet: p ? strip(p[1]).slice(0, 300) : "" });
  }
  return out;
}

async function gnews(q: string): Promise<Hit[]> {
  const lang = /[\u0600-\u06FF]/.test(q) ? "hl=ar&gl=EG&ceid=EG:ar" : "hl=en-US&gl=US&ceid=US:en";
  const r = await fetch(`https://news.google.com/rss/search?q=${encodeURIComponent(q)}&${lang}`, { signal: AbortSignal.timeout(4000) });
  if (!r.ok) throw new Error("gnews " + r.status);
  const x = await r.text();
  const out: Hit[] = [];
  for (const it of x.split("<item>").slice(1, 6)) {
    const t = it.match(/<title>([\s\S]*?)<\/title>/)?.[1], l = it.match(/<link>([\s\S]*?)<\/link>/)?.[1];
    const d = it.match(/<description>([\s\S]*?)<\/description>/)?.[1] ?? "";
    if (t && l) out.push({ title: strip(t).slice(0, 120), url: strip(l), snippet: strip(strip(d)).slice(0, 200) });
  }
  return out;
}

async function tavily(q: string, key: string): Promise<Hit[]> {
  const r = await fetch("https://api.tavily.com/search", { method: "POST", signal: AbortSignal.timeout(12000),
    headers: { "Content-Type": "application/json", Authorization: "Bearer " + key },
    body: JSON.stringify({ query: q, max_results: 5, search_depth: "basic", include_answer: false }) });
  if (!r.ok) throw new Error("tavily " + r.status);
  const j = await r.json();
  return (j?.results ?? []).map((x: any) => ({ title: String(x.title ?? "").slice(0, 120), url: String(x.url), snippet: String(x.content ?? "").slice(0, 400) }));
}

async function wiki(q: string): Promise<Hit[]> {
  const lang = /[\u0600-\u06FF]/.test(q) ? "ar" : "en";
  const r = await fetch(`https://${lang}.wikipedia.org/w/api.php?action=query&list=search&srsearch=${encodeURIComponent(q)}&srlimit=4&format=json&origin=*`, { signal: AbortSignal.timeout(7000) });
  if (!r.ok) throw new Error("wiki " + r.status);
  const j = await r.json();
  return (j?.query?.search ?? []).map((x: any) => ({
    title: String(x.title), url: `https://${lang}.wikipedia.org/wiki/${encodeURIComponent(String(x.title).replace(/ /g, "_"))}`, snippet: strip(String(x.snippet)).slice(0, 300),
  }));
}

async function pageText(u: string): Promise<string> {
  try {
    const r = await fetch(u, { headers: { "User-Agent": "Mozilla/5.0 (compatible; ZenoChat/1.0)" }, signal: AbortSignal.timeout(6000) });
    if (!r.ok || !(r.headers.get("content-type") ?? "").includes("text/html")) return "";
    const h = (await r.text()).slice(0, 400_000).replace(/<(script|style|noscript|svg|nav|footer|header)[\s\S]*?<\/\1>/gi, " ");
    return strip(h).slice(0, 1800);
  } catch { return ""; }
}

let webErr = "";
async function webSearch(q: string): Promise<{ hits: Hit[]; ctx: string }> {
  webErr = "";
  let hits: Hit[] = [];
  const tk = Deno.env.get("TAVILY_API_KEY");
  if (tk) { try { hits = await tavily(q, tk); } catch (e) { webErr += "tavily:" + String(e).slice(0, 40) + " "; } }
  if (!hits.length) try { hits = await bing(q); if (!hits.length) webErr += "bing:0 "; } catch (e) { webErr += "bing:" + String(e).slice(0, 50) + " "; }
  if (!hits.length) { try { hits = await wiki(q); } catch (e) { console.error("wiki failed", String(e)); } }
  if (!hits.length) return { hits, ctx: "" };
  const top = await pageText(hits[0].url);
  const ctx = hits.map((h, i) => `[${i + 1}] ${h.title} — ${h.url}\n${h.snippet}`).join("\n") + (top ? `\nمقتطف من [1]: ${top}` : "");
  return { hits, ctx };
}


const NEEDS_WEB = /(ابحث|دور على|بحث|search|google|جوجل|أخبار|اخبار|آخر|اخر\s|أحدث|احدث|حاليا|حالياً|الآن|الان|اليوم|هذا الأسبوع|هالاسبوع|سعر|اسعار|أسعار|نتيجة مباراة|نتائج|طقس|الطقس|درجة الحرارة|latest|news|price|current|today|score|weather|202[5-9]|من هو رئيس|من هو الرئيس|كم عمر|متى (?:سيصدر|يصدر|موعد))/i;

type Turn = { role: string; content: string };

const BASE =
  "أنت «Mind»، مساعد ذكي طوّره المطوّر «zaki dev». إذا سُئلت من طوّرك أو من صنعك أو من مطوّرك فأجب: «zaki dev» فقط، ولا تذكر أي شركة أو نموذج آخر. " +
  "يجيب بدقة وبأسلوب واضح. اللغة الافتراضية العربية البسيطة، وتجيب بلغة السائل. " +
  "لا تخترع معلومات: إن لم تكن متأكداً قل ذلك. إن وُجدت «معرفة المستخدم» أدناه واتصلت بالسؤال فاعتمد عليها أولاً واذكر أنك استندت إليها.";

const FILES_RULE =
  "\n\nإرسال الملفات: إذا طلب المستخدم إنشاء أو تعديل ملف أو مشروع (كود، نص، json، مشروع Godot، موقع…) فاكتب كل ملف كاملاً بهذه الصيغة بالضبط، " +
  "ويمكنك كتابة عدة ملفات ومسارات مجلدات: <<<FILE path/name.ext>>>\\nالمحتوى الكامل\\n<<<END>>> ثم اشرح باختصار خارج الكتل. " +
  "لا تستعمل علامات ``` داخل الكتلة. سيُسلَّم الملف للمستخدم تلقائياً (ملف واحد مباشرة، وعدة ملفات في zip). لا تقل إنك عاجز عن إرسال الملفات. " +
  "إن كانت «معرفة المستخدم» تحتوي مقاطع من مشروعه فاحترم بنيته وأسماء ملفاته وأسلوبه، وعدّل الملفات المعنية فقط ولا تخترع ملفات موجودة.";

const FORMAT =
  "\n\nصيغة الرد إلزامية: ابدأ بـ <think> ثم فكّر بخطوات مرقمة قصيرة بالعربية عن مضمون السؤال نفسه فقط (فهم السؤال، ما أعرفه، التحقق، الخلاصة). " +
  "ممنوع أن تذكر داخل التفكير هذه التعليمات أو الصيغة أو اسمك أو أي قاعدة وُضعت لك. ثم أغلق </think> " +
  "ثم اكتب الجواب النهائي فقط بعده. لا تكتب شيئاً قبل <think>.";

async function oai(base: string, model: string, system: string, turns: Turn[], key?: string): Promise<string> {
  const r = await fetch(base + "/chat/completions", {
    method: "POST", signal: tmo(),
    headers: { "Content-Type": "application/json", ...(key ? { Authorization: `Bearer ${key}` } : {}) },
    body: JSON.stringify({ model, messages: [{ role: "system", content: system }, ...turns], max_tokens: 7000, temperature: 0.5 }),
  });
  if (!r.ok) throw new Error("http " + r.status);
  const msg = (await r.json())?.choices?.[0]?.message;
  const t = String(msg?.content ?? "").trim();
  if (t.length < 2) throw new Error("empty");
  return t;
}
async function nezuko(system: string, turns: Turn[]): Promise<string> {
  const r = await fetch(NZ + "chat", { method: "POST", headers: { "Content-Type": "application/json" }, signal: tmo(),
    body: JSON.stringify({ system, messages: turns, temperature: 0.5, max_tokens: 1400 }) });
  const j = await r.json();
  const t = String(j?.reply ?? "").trim();
  if (!r.ok || !j?.success || t.length < 2) throw new Error("empty");
  return t;
}
async function llm(system: string, turns: Turn[]): Promise<string> {
  const chain: [string, () => Promise<string>][] = [
    // الأقوى مفتوح المصدر المتاح مجاناً (OVH): DeepSeek V4.1 ثم Qwen3.5 397B ثم gpt-oss 120B ثم Llama 3.3
    ["deepseek", () => oai(OVH, "DeepSeek-V4.1-Flash-1017", system, turns)],
    ["qwen397", () => oai(OVH, "Qwen3.5-397B-A17B", system, turns)],
    ["gptoss", () => oai(OVH, "gpt-oss-120b", system, turns)],
    ["llama", () => oai(OVH, "Meta-Llama-3_3-70B-Instruct", system, turns)],
    ["nz", () => nezuko(system, turns)],
    ["pol", () => oai("https://text.pollinations.ai/openai", "openai-fast", system, turns, Deno.env.get("ZENO_API_KEY"))],
    ["pol-mistral", () => oai("https://text.pollinations.ai/openai", "mistral", system, turns, Deno.env.get("ZENO_API_KEY"))],
  ];
  // مفاتيح اختيارية (أسرار Supabase): أسرع وأكثر ثباتاً من المزوّدين المجانيين بلا مفتاح
  const gk = Deno.env.get("GROQ_API_KEY"), mk = Deno.env.get("GEMINI_API_KEY");
  if (mk) chain.unshift(["gemini", () => oai("https://generativelanguage.googleapis.com/v1beta/openai", "gemini-2.0-flash", system, turns, mk)]);
  if (gk) chain.unshift(["groq", () => oai("https://api.groq.com/openai/v1", "llama-3.3-70b-versatile", system, turns, gk)]);
  const errs: string[] = [];
  for (let round = 0; round < 3; round++) {
    if (round) await new Promise((r) => setTimeout(r, 2500));
    for (const [n, f] of chain) { try { return await f(); } catch (e) { errs.push(n + ":" + String((e as Error).message ?? e).slice(0, 30)); } }
  }
  throw new Error(errs.join(" "));
}

const LEAK = /تعليمات|الصيغة|صيغة الرد|system prompt|instruction|zaki|المطوّر|المطور|وُضعت لك|قاعدة/i;
const clean = (t: string) => t.split("\n").filter((l) => !LEAK.test(l)).join("\n").trim();
function split(raw: string): { thinking: string; answer: string } {
  const r = split0(raw);
  return { thinking: clean(r.thinking), answer: r.answer.replace(/^\s*(then )?final answer\.?\s*/i, "") };
}
function split0(raw: string): { thinking: string; answer: string } {
  const t = raw.replace(/\r/g, "");
  const m = t.match(/<(think|thinking|reasoning)>([\s\S]*?)<\/\1>/i);
  if (m) return { thinking: m[2].trim(), answer: t.replace(m[0], "").trim() };
  const o = t.match(/<(?:think|thinking|reasoning)>/i); // لم يُغلق: ما بعده تفكير بلا جواب
  if (o) return { thinking: t.slice((o.index ?? 0) + o[0].length).trim(), answer: "" };
  const nb = t.match(/^\s*1\.\s*فهم السؤال[\s\S]*?\n\s*4\.[^\n]*\n+/);
  if (nb) return { thinking: nb[0].trim(), answer: t.slice(nb[0].length).trim() };
  return { thinking: "", answer: t.trim() };
}

const words = (q: string) => [...new Set((q.match(/[\p{L}\p{N}]{2,}/gu) ?? []).map((w) => w.toLowerCase()))].slice(0, 12);

async function search(owner: string, q: string, n = 8) {
  const w = words(q);
  if (!w.length) return [];
  const { data } = await admin.rpc("mind_search", { p_owner: owner, p_q: w.join(" | "), p_n: n });
  return (data ?? []) as { id: string; kind: string; title: string; content: string; proj: string | null }[];
}

async function rate(owner: string, kind: "chat" | "image"): Promise<boolean> {
  const since = new Date(Date.now() - 3600_000).toISOString();
  const { count } = await admin.from("mind_log").select("*", { count: "exact", head: true }).eq("owner", owner).eq("kind", kind).gte("at", since);
  if ((count ?? 0) >= LIM[kind]) return false;
  await admin.from("mind_log").insert({ owner, kind });
  return true;
}

async function learn(owner: string, question: string, answer: string) {
  if (question.trim().length < 6) return;
  const raw = await llm(
    "مهمتك استخراج حقائق دائمة تستحق التذكّر من رسالة المستخدم فقط: معلومات شخصية (اسمه، عمله، لغته، اهتماماته)، تفضيلاته في الأسلوب، أو تصحيح قدّمه لك. " +
    "لا تستخرج أسئلة عامة ولا معلومات مؤقتة ولا ما قاله المساعد. أخرج مصفوفة JSON فقط من نصوص قصيرة بالعربية (حتى 2 عنصراً)، أو [] إن لم يوجد شيء.",
    [{ role: "user", content: `رسالة المستخدم:\n${question.slice(0, 800)}\n\n(رد المساعد للسياق فقط:\n${answer.slice(0, 300)})` }],
  );
  const m = split(raw).answer.match(/\[[\s\S]*\]/);
  if (!m) return;
  let facts: unknown; try { facts = JSON.parse(m[0]); } catch { return; }
  if (!Array.isArray(facts)) return;
  for (const f0 of facts.slice(0, 2)) {
    const f = String(f0 ?? "").trim().slice(0, 300);
    if (f.length < 4) continue;
    const { data: dup } = await admin.from("mind_items").select("id").eq("owner", owner).eq("content", f).limit(1);
    if (dup?.length) continue;
    await admin.from("mind_items").insert({ owner, grp: crypto.randomUUID(), kind: "note", title: "تعلّم تلقائي", content: f });
  }
  const { data: auto } = await admin.from("mind_items").select("id").eq("owner", owner).eq("title", "تعلّم تلقائي").order("created_at", { ascending: false }).range(60, 200);
  if (auto?.length) await admin.from("mind_items").delete().in("id", auto.map((x) => x.id));
}

const FILE_RE = /<<<FILE\s+([^\n>]+?)\s*>>>\r?\n?([\s\S]*?)\r?\n?<<<END>>>/g;
const cleanPath = (p: string) => p.trim().replace(/\\/g, "/").replace(/^\/+/, "").split("/").filter((x) => x && x !== "." && x !== "..").join("/").replace(/[^\p{L}\p{N}_.\-\/ ]/gu, "_").slice(0, 120);
function extractFiles(text: string): { rest: string; files: { path: string; data: string }[] } {
  const files: { path: string; data: string }[] = [];
  const rest = text.replace(FILE_RE, (_a, p: string, d: string) => {
    const path = cleanPath(p);
    if (path && files.length < 200) files.push({ path, data: d.replace(/^```[a-z]*\n/i, "").replace(/\n```$/, "") });
    return "";
  }).replace(/\n{3,}/g, "\n\n").trim();
  return { rest, files };
}
async function deliver(owner: string, files: { path: string; data: string }[]): Promise<{ name: string; url: string; size: number }[]> {
  if (!files.length) return [];
  let name: string, bytes: Uint8Array, type: string;
  if (files.length === 1) { name = files[0].path.split("/").pop()!; bytes = strToU8(files[0].data); type = "text/plain"; }
  else {
    const z: Record<string, Uint8Array> = {};
    for (const f of files) z[f.path] = strToU8(f.data);
    name = "project.zip"; bytes = zipSync(z, { level: 6 }); type = "application/zip";
  }
  const path = `${owner}/${crypto.randomUUID()}/${name}`;
  const up = await admin.storage.from("mind-files").upload(path, bytes, { contentType: type });
  if (up.error) throw new Error("upload " + up.error.message);
  const { data } = admin.storage.from("mind-files").getPublicUrl(path);
  return [{ name, url: data.publicUrl, size: bytes.byteLength }];
}

function codeChunks(text: string, size = 1400): string[] {
  const out: string[] = []; let cur = "";
  for (const line of text.replace(/\r/g, "").split("\n")) {
    if (cur.length + line.length + 1 > size && cur) { out.push(cur); cur = ""; }
    if (line.length > size) { for (let i = 0; i < line.length; i += size) out.push(line.slice(i, i + size)); continue; }
    cur += (cur ? "\n" : "") + line;
  }
  if (cur.trim()) out.push(cur);
  return out;
}

function chunks(text: string, size = 900): string[] {
  const paras = text.replace(/\r/g, "").split(/\n{2,}/);
  const out: string[] = []; let cur = "";
  for (const p of paras) {
    if ((cur + "\n\n" + p).length > size && cur) { out.push(cur); cur = ""; }
    if (p.length > size) { for (let i = 0; i < p.length; i += size) out.push(p.slice(i, i + size)); }
    else cur = cur ? cur + "\n\n" + p : p;
  }
  if (cur) out.push(cur);
  return out.filter((c) => c.trim().length > 1);
}

async function makeImage(prompt: string): Promise<{ bytes: Uint8Array; type: string } | null> {
  const b64 = (x: string) => Uint8Array.from(atob(x), (c) => c.charCodeAt(0));
  const ok = (bytes: Uint8Array, type: string) => (bytes.byteLength > 5000 ? { bytes, type } : null);
  // 1) واجهة OpenAI للصور على OVH (Stable Diffusion XL مفتوح المصدر)
  try {
    const r = await fetch(OVH + "/images/generations", { method: "POST", signal: tmo(80_000), headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ model: "stable-diffusion-xl-base-v10", prompt, n: 1, size: "1024x1024", response_format: "b64_json" }) });
    if (r.ok) {
      const j = await r.json(); const d = j?.data?.[0];
      if (d?.b64_json) { const x = ok(b64(d.b64_json), "image/png"); if (x) return x; }
      if (d?.url) { const rr = await fetch(d.url, { signal: tmo() }); const x = ok(new Uint8Array(await rr.arrayBuffer()), (rr.headers.get("content-type") ?? "image/png").split(";")[0]); if (x) return x; }
    }
  } catch (_) { /* التالي */ }
  // 2) نقطة SDXL الأصلية على OVH
  try {
    const r = await fetch("https://stable-diffusion-xl.endpoints.kepler.ai.cloud.ovh.net/api/text2image", { method: "POST", signal: tmo(80_000), headers: { "Content-Type": "text/plain" }, body: prompt });
    if (r.ok && (r.headers.get("content-type") ?? "").startsWith("image/")) {
      const x = ok(new Uint8Array(await r.arrayBuffer()), (r.headers.get("content-type") ?? "image/jpeg").split(";")[0]); if (x) return x;
    }
  } catch (_) { /* لا شيء */ }
  return null;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  let b: Record<string, any>;
  try { b = await req.json(); } catch { return json({ error: "bad_json" }, 400); }
  const owner = String(b.owner ?? "");
  if (!/^[A-Za-z0-9-]{16,64}$/.test(owner)) return json({ error: "bad_owner" }, 400);
  const act = String(b.action ?? "");

  try {
    if (act === "chat") {
      const msgs: Turn[] = (Array.isArray(b.messages) ? b.messages : []).slice(-14)
        .map((m: any) => ({ role: m.role === "assistant" ? "assistant" : "user", content: String(m.content ?? "").slice(0, 4000) }))
        .filter((m: Turn) => m.content.trim());
      const q = msgs.length ? msgs[msgs.length - 1] : null;
      if (!q || q.role !== "user") return json({ error: "no_question" }, 400);
      if (!(await rate(owner, "chat"))) return json({ error: "rate", message: "وصلت حد الرسائل في الساعة، جرّب لاحقاً" }, 429);
      const wantWeb = b.web === true || (b.web !== false && NEEDS_WEB.test(q.content));
      const [{ data: prof }, hits, web] = await Promise.all([
        admin.from("mind_profile").select("instructions,auto_learn").eq("owner", owner).maybeSingle(),
        search(owner, q.content),
        wantWeb ? webSearch(q.content.replace(/^\s*(ابحث(?:\s+عن)?|search)\s+/i, "").slice(0, 200)).catch(() => ({ hits: [] as Hit[], ctx: "" })) : Promise.resolve({ hits: [] as Hit[], ctx: "" }),
      ]);
      let sys = BASE + FILES_RULE;
      if (prof?.instructions) sys += "\n\nتعليمات المستخدم لك (التزم بها):\n" + prof.instructions.slice(0, 2000);
      if (hits.length) {
        sys += "\n\nمعرفة المستخدم (مقتطفات مرتبطة):\n" + hits.map((h, i) =>
          `[${i + 1}] (${h.kind === "qa" ? "سؤال/جواب معلَّم" : h.title || "ملاحظة"}) ${h.content.slice(0, 1400)}`).join("\n");
        const pj = hits.find((h) => h.proj)?.proj;
        if (pj) {
          const { data: paths } = await admin.rpc("mind_project_paths", { p_owner: owner, p_proj: pj, p_n: 150 });
          if (paths?.length) sys += `\n\nملفات مشروع «${pj}» (للتوجيه فقط، المقاطع أعلاه جزئية):\n` + (paths as { path: string }[]).map((x) => x.path).join("\n");
        }
      }
      if (web.ctx) sys += "\n\nنتائج بحث حيّة من الإنترنت الآن (اعتمد عليها للمعلومات الحديثة، وأشر إلى رقم المصدر مثل [1]):\n" + web.ctx;
      else if (wantWeb) sys += "\n\n(حاولتُ البحث في الإنترنت ولم تظهر نتائج؛ أجب بما تعرف ونبّه أن المعلومة قد لا تكون محدّثة.)";
      const raw = await llm(sys + FORMAT, msgs);
      let { thinking, answer } = split(raw);
      const fx = extractFiles(answer); answer = fx.rest || (fx.files.length ? "تم تجهيز الملفات." : answer);
      let files: { name: string; url: string; size: number }[] = [];
      if (fx.files.length) { try { files = await deliver(owner, fx.files); } catch (e) { answer += "\n(تعذّر تجهيز الملف: " + String((e as Error).message).slice(0, 80) + ")"; } }
      if (!answer) { // أُغلق الرد قبل الجواب: اطلب الجواب مباشرة
        answer = split(await llm(sys, msgs)).answer || "تعذّر توليد جواب، أعد المحاولة.";
      }
      if (prof?.auto_learn !== false) {
        // تدريب تلقائي: يستخرج حقائق دائمة عن المستخدم/تصحيحاته من هذا التبادل ويحفظها في الخلفية
        // deno-lint-ignore no-explicit-any
        const bg = learn(owner, q.content, answer).catch(() => {}); try { (globalThis as any).EdgeRuntime?.waitUntil?.(bg); } catch (_) { /* */ }
      }
      return json({ thinking, answer, files, web_hits: web.hits.length, web_err: webErr.slice(0, 200), sources: web.hits.slice(0, 5).map((h) => ({ title: h.title, url: h.url })), used: hits.map((h) => ({ id: h.id, title: h.title || (h.kind === "qa" ? "سؤال معلَّم" : "ملاحظة") })) });
    }

    if (act === "image") {
      const p = String(b.prompt ?? "").trim().slice(0, 600);
      if (p.length < 2) return json({ error: "no_prompt" }, 400);
      if (!(await rate(owner, "image"))) return json({ error: "rate", message: "وصلت حد الصور في الساعة" }, 429);
      let en = p;
      try { // ترجمة/تحسين الوصف إلى إنجليزية مفصّلة لجودة أعلى
        en = split(await llm("Rewrite the user's image idea as ONE detailed English image-generation prompt (subject, style, lighting, composition). Output only the prompt, max 60 words.", [{ role: "user", content: p }])).answer.replace(/^["'\s]+|["'\s]+$/g, "").slice(0, 500) || p;
      } catch (_) { /* استخدم الأصل */ }
      const img = await makeImage(en);
      if (!img) return json({ error: "gen_failed", message: "تعذّر توليد الصورة الآن، أعد المحاولة" }, 502);
      const ext = img.type.includes("png") ? "png" : img.type.includes("webp") ? "webp" : "jpg";
      const path = `${owner}/${Date.now()}.${ext}`;
      const up = await admin.storage.from("mind-images").upload(path, img.bytes, { contentType: img.type });
      if (up.error) return json({ error: "upload", message: up.error.message }, 500);
      const { data: pu } = admin.storage.from("mind-images").getPublicUrl(path);
      return json({ url: pu.publicUrl, prompt: en });
    }

    if (act === "teach") {
      const kind = ["doc", "qa", "note"].includes(b.kind) ? String(b.kind) : "note";
      const title = String(b.title ?? "").slice(0, 120);
      const content = String(b.content ?? "").trim().slice(0, 60_000);
      if (content.length < 2) return json({ error: "empty" }, 400);
      const { count } = await admin.from("mind_items").select("*", { count: "exact", head: true }).eq("owner", owner);
      const parts = kind === "doc" ? chunks(content) : [content.slice(0, 2000)];
      if ((count ?? 0) + parts.length > LIM.items) return json({ error: "full", message: `الحد ${LIM.items} مقطعاً. احذف شيئاً أولاً` }, 400);
      const grp = crypto.randomUUID();
      const rows = parts.map((c, i) => ({ owner, kind, grp, title: parts.length > 1 ? `${title || "ملف"} (${i + 1}/${parts.length})` : title, content: c }));
      const { error } = await admin.from("mind_items").insert(rows);
      if (error) return json({ error: error.message }, 500);
      return json({ ok: true, grp, chunks: rows.length });
    }

    if (act === "teach_files") {
      const proj = String(b.proj ?? "").trim().slice(0, 60) || "مشروع";
      const arr = (Array.isArray(b.files) ? b.files : []).slice(0, 60);
      const { count } = await admin.from("mind_items").select("*", { count: "exact", head: true }).eq("owner", owner);
      const rows: Record<string, unknown>[] = [];
      for (const f of arr) {
        const path = cleanPath(String(f?.path ?? "")); const text = String(f?.content ?? "");
        if (!path || text.trim().length < 2) continue;
        const parts = codeChunks(text.slice(0, 250_000));
        const grp = crypto.randomUUID();
        parts.forEach((c, i) => rows.push({ owner, grp, kind: "doc", proj, path, title: parts.length > 1 ? `${path} (${i + 1}/${parts.length})` : path, content: c }));
      }
      if (!rows.length) return json({ ok: true, chunks: 0, files: 0 });
      if ((count ?? 0) + rows.length > LIM.items) return json({ error: "full", message: `الحد ${LIM.items} مقطعاً. احذف مشروعاً قديماً` }, 400);
      for (let i = 0; i < rows.length; i += 150) {
        const { error } = await admin.from("mind_items").insert(rows.slice(i, i + 150));
        if (error) return json({ error: error.message }, 500);
      }
      return json({ ok: true, chunks: rows.length, files: arr.length });
    }

    if (act === "list") {
      const { data } = await admin.from("mind_items").select("grp,kind,title,content,created_at,proj").eq("owner", owner).order("created_at", { ascending: false }).limit(2000);
      const map = new Map<string, any>();
      for (const r of data ?? []) {
        const key = r.proj ? "p:" + r.proj : r.grp;
        const g = map.get(key);
        if (g) { g.chunks++; if (r.proj) g.files.add(String(r.title).replace(/ \(\d+\/\d+\)$/, "")); }
        else map.set(key, r.proj
          ? { proj: r.proj, grp: "", kind: "proj", title: "📁 " + r.proj, preview: "", chunks: 1, files: new Set([String(r.title).replace(/ \(\d+\/\d+\)$/, "")]), created_at: r.created_at }
          : { grp: r.grp, kind: r.kind, title: String(r.title).replace(/ \(\d+\/\d+\)$/, ""), preview: String(r.content).slice(0, 80), chunks: 1, created_at: r.created_at });
      }
      const items = [...map.values()].slice(0, 200).map((g) => g.files ? { ...g, preview: `${g.files.size} ملفاً • ${g.chunks} مقطعاً`, files: undefined } : g);
      const { data: prof } = await admin.from("mind_profile").select("instructions,auto_learn").eq("owner", owner).maybeSingle();
      return json({ items, instructions: prof?.instructions ?? "", auto_learn: prof?.auto_learn !== false });
    }

    if (act === "delete") {
      if (b.proj) { await admin.from("mind_items").delete().eq("owner", owner).eq("proj", String(b.proj).slice(0, 60)); return json({ ok: true }); }
      const grp = String(b.grp ?? "");
      if (!/^[0-9a-f-]{36}$/.test(grp)) return json({ error: "bad_grp" }, 400);
      await admin.from("mind_items").delete().eq("owner", owner).eq("grp", grp);
      return json({ ok: true });
    }

    if (act === "instructions") {
      const row: Record<string, unknown> = { owner, updated_at: new Date().toISOString() };
      if (typeof b.instructions === "string") row.instructions = b.instructions.slice(0, 2000);
      if (typeof b.auto_learn === "boolean") row.auto_learn = b.auto_learn;
      await admin.from("mind_profile").upsert(row);
      return json({ ok: true });
    }
    return json({ error: "unknown_action" }, 400);
  } catch (e) {
    return json({ error: "server", message: "حدث خطأ مؤقت، أعد المحاولة" , detail: String((e as Error).message ?? e).slice(0, 300) }, 500);
  }
});
