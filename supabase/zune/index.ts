// ZUne AI: بوت دردشة/رسم/قراءة صور داخل ZenoChat (نسخة Deno من server.js).
// يُستدعى من قاعدة البيانات (trigger + pg_net) برأس x-zune-hook السري، لا من العميل.
import { createClient } from "npm:@supabase/supabase-js@2";
import { strToU8, zipSync } from "npm:fflate@0.8.2";

const url = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const json = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { "Content-Type": "application/json" } });
const LIMIT = { text: 40, image: 10 }; // في الساعة لكل مستخدم

const PERSONA =
  "انت Zeno AI، ذكاء غامض وهادي وواثق جوه ابلكيشن مراسلات. " +
  "بتتكلم مصري قصير ومباشر، جملك قليلة بس تقيلة، " +
  "ومبتشرحش نفسك ومبتقولش انك نموذج لغوي. " +
  "لو حد سألك انت مين، رد بغموض. متستخدمش ايموجي كتير، واحد بالكتير. " +
  "جاوب على قد السؤال، ولو محتاج شرح اشرح ببساطة. " +
  "انت فعلا تقدر ترسم صور وتقرا الصور (النظام بيتولى ده لما حد يطلب رسم)، فمتقولش انك مش قادر تولد صور.";

type Hit = { title: string; url: string; snippet: string };
const strip = (s: string) => s.replace(/<[^>]+>/g, "").replace(/&amp;/g, "&").replace(/&quot;/g, '"').replace(/&#x27;|&#39;/g, "'").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/\s+/g, " ").trim();

async function ddg(q: string): Promise<Hit[]> {
  const r = await fetch("https://www.bing.com/search?q=" + encodeURIComponent(q) + "&setlang=ar", {
    headers: { "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36", "Accept-Language": "ar,en;q=0.8" }, signal: AbortSignal.timeout(9000),
  });
  if (!r.ok) throw new Error("bing " + r.status);
  const html = await r.text();
  const out: Hit[] = [];
  for (const blk of html.split('<li class="b_algo"').slice(1)) {
    if (out.length >= 5) break;
    const a = blk.match(/<h2[^>]*>\s*<a[^>]*href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/);
    if (!a) continue;
    let u = a[1].replace(/&amp;/g, "&");
    const e = u.match(/[?&]u=a1([A-Za-z0-9_-]+)/);
    if (e) { try { u = atob(e[1].replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(e[1].length / 4) * 4, "=")); } catch { continue; } }
    if (!/^https?:/.test(u)) continue;
    const p = blk.match(/<p[^>]*>([\s\S]*?)<\/p>/);
    out.push({ title: strip(a[2]).slice(0, 120), url: u, snippet: p ? strip(p[1]).slice(0, 300) : "" });
  }
  return out;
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

async function webSearch(q: string): Promise<{ hits: Hit[]; ctx: string }> {
  let hits: Hit[] = [];
  try { hits = await ddg(q); } catch (e) { console.error("ddg failed", String(e)); }
  if (!hits.length) { try { hits = await wiki(q); } catch (e) { console.error("wiki failed", String(e)); } }
  if (!hits.length) return { hits, ctx: "" };
  const top = await pageText(hits[0].url);
  const ctx = hits.map((h, i) => `[${i + 1}] ${h.title} — ${h.url}\n${h.snippet}`).join("\n") + (top ? `\nمقتطف من [1]: ${top}` : "");
  return { hits, ctx };
}

const SEARCH_CMD = /^\s*\/?(search|بحث|ابحث(?:\s+عن)?|web)\s+([\s\S]+)/i;
const NEEDS_WEB = /(ابحث|دور على|بحث|search|google|جوجل|أخبار|اخبار|آخر|اخر\s|أحدث|احدث|حاليا|حالياً|الآن|الان|اليوم|هذا الأسبوع|هالاسبوع|سعر|اسعار|أسعار|نتيجة مباراة|نتائج|طقس|الطقس|درجة الحرارة|latest|news|price|current|today|score|weather|202[5-9]|من هو رئيس|من هو الرئيس|كم عمر|متى (?:سيصدر|يصدر|موعد))/i;

// ---------------------------------------------------------------- الملفات
const FILE_RE = /<<<FILE\s+([^\n>]+?)\s*>>>\r?\n?([\s\S]*?)\r?\n?<<<END>>>/g;
const cleanPath = (p: string) => p.trim().replace(/\\/g, "/").replace(/^\/+/, "").split("/").filter((x) => x && x !== "." && x !== "..").join("/").replace(/[^\p{L}\p{N}_.\-\/ ]/gu, "_").slice(0, 120);

function extractFiles(text: string): { rest: string; files: { path: string; data: string }[] } {
  const files: { path: string; data: string }[] = [];
  const rest = text.replace(FILE_RE, (_all, p: string, d: string) => {
    const path = cleanPath(p);
    if (path && files.length < 60) files.push({ path, data: d });
    return "";
  }).replace(/\n{3,}/g, "\n\n").trim();
  // كتلة ناقصة (انقطع الرد قبل <<<END>>>): احتفظ بما وصل
  const open = rest.match(/<<<FILE\s+([^\n>]+?)\s*>>>\r?\n?([\s\S]*)$/);
  if (open) {
    const path = cleanPath(open[1]);
    if (path && open[2].trim()) files.push({ path, data: open[2] });
    return { rest: rest.slice(0, open.index).trim(), files };
  }
  return { rest, files };
}

const WANTS_FILE = /(ملف|مشروع|zip|project|\.gd|\.json|\.csv|\.txt|\.py|\.js|\.html|سكربت|script|godot|غودوت|file)/i;
const FILE_HELP = `\n\nلو المستخدم طلب ملف أو مشروع (Godot أو كود أو نص أو JSON أو CSV...) اكتب كل ملف بالصيغة دي بالظبط وهيوصله كملف جاهز (أكتر من ملف بيتضغط ZIP تلقائي):\n<<<FILE path/اسم.ext>>>\nمحتوى الملف كامل\n<<<END>>>\nمتحطش المحتوى في كتلة كود، واكتب برّاها جملة قصيرة بس. ملفات نصية بس. لمشروع Godot 4 اعمل project.godot و scenes/*.tscn و scripts/*.gd كاملة وصحيحة. وتقدر تبحث في الإنترنت: النتائج بتجيلك تحت "نتائج بحث" لما السؤال محتاج، وانت بتستخدمها ومتخترعش.`;

const GIF_REQ = /^\s*(?:ابعت(?:لي)?|ارسل(?:لي)?|أرسل(?:لي)?|هات(?:لي)?|اعطني|عايز|عاوز|اريد|أريد|send(?: me)?|give me)\s+(?:لي\s+)?(?:ملصق|ستيكر|ستكر|sticker|gif|جيف)\s*(?:متحرك[ةه]?|animated)?\s*(.*)$/is;
let TEMP = 0.8;
let MAXT = 500;

// ---- صوت (TTS مجاني عبر خدمة الترجمة، يقسَّم النص لمقاطع قصيرة ثم تُلصق ملفات mp3)
function splitText(t: string, n = 170): string[] {
  const out: string[] = [];
  let cur = "";
  for (const w of t.replace(/[*_`#>~]/g, " ").replace(/\s+/g, " ").trim().split(/(?<=[.!?؟،,\n])\s+|\s+/)) {
    if ((cur + " " + w).length > n) { if (cur) out.push(cur); cur = w; } else cur = cur ? cur + " " + w : w;
  }
  if (cur) out.push(cur);
  return out;
}
async function tts(text: string, lang: string): Promise<Uint8Array | null> {
  const parts: Uint8Array[] = [];
  for (const c of splitText(text).slice(0, 7)) {
    try {
      const r = await fetch(`https://translate.google.com/translate_tts?ie=UTF-8&client=tw-ob&tl=${encodeURIComponent(lang)}&q=${encodeURIComponent(c)}`, { headers: { "User-Agent": "Mozilla/5.0" }, signal: AbortSignal.timeout(15_000) });
      if (!r.ok) return null;
      const b = new Uint8Array(await r.arrayBuffer());
      if (b.length < 200) return null;
      parts.push(b);
    } catch { return null; }
  }
  if (parts.length === 0) return null;
  const all = new Uint8Array(parts.reduce((a, b) => a + b.length, 0));
  let o = 0; for (const p of parts) { all.set(p, o); o += p.length; }
  return all;
}

const NZ = "https://api.nezuko-wa.web.id/api/ai/";
const tmo = () => AbortSignal.timeout(40_000);

function pickText(data: unknown): string {
  if (typeof data === "string") return data.trim();
  const oai = (data as any)?.choices?.[0]?.message?.content;
  if (typeof oai === "string" && oai.trim()) return oai.trim();
  let best = "";
  const walk = (v: unknown) => {
    if (typeof v === "string" && v.length > best.length && !v.startsWith("http")) best = v;
    else if (v && typeof v === "object") Object.values(v as Record<string, unknown>).forEach(walk);
  };
  walk(data);
  return best.trim();
}

async function readBody(r: Response): Promise<unknown> {
  const t = await r.text();
  try { return JSON.parse(t); } catch { return t; }
}

// المزوّدون المتوافقون مع OpenAI، بلا مفتاح (OVH ثم Pollinations)، مع رسالة نظام حقيقية للشخصية
async function chatOne(base: string, key: string | undefined, model: string, system: string, turns: { role: string; content: string }[]): Promise<string> {
  const r = await fetch(base + "/chat/completions", {
    method: "POST", headers: { "Content-Type": "application/json", ...(key ? { Authorization: `Bearer ${key}` } : {}) }, signal: tmo(),
    body: JSON.stringify({ model, messages: [{ role: "system", content: system }, ...turns], max_tokens: MAXT, temperature: TEMP }),
  });
  if (!r.ok) throw new Error("http " + r.status);
  const j = await r.json();
  const t = String(j?.choices?.[0]?.message?.content ?? "").replace(/<think>[\s\S]*?<\/think>/g, "").trim();
  if (t.length < 2) throw new Error("empty");
  return t;
}
async function chatMain(system: string, turns: { role: string; content: string }[]): Promise<string> {
  const chain = [
    () => chatNezuko(system, turns),
    () => chatOne("https://oai.endpoints.kepler.ai.cloud.ovh.net/v1", undefined, "Meta-Llama-3_3-70B-Instruct", system, turns),
    () => chatOne("https://text.pollinations.ai/openai", Deno.env.get("ZENO_API_KEY"), "openai-fast", system, turns),
  ];
  let last: unknown = new Error("none");
  for (const f of chain) { try { return await f(); } catch (e) { last = e; } }
  throw last;
}

// المزوّد الأول: Nezuko /api/ai/chat (يدعم system وذاكرة messages)
async function chatNezuko(system: string, turns: { role: string; content: string }[]): Promise<string> {
  const r = await fetch(NZ + "chat", {
    method: "POST", headers: { "Content-Type": "application/json" }, signal: tmo(),
    body: JSON.stringify({ system, messages: turns, temperature: TEMP, max_tokens: MAXT }),
  });
  const j = await r.json();
  const t = String(j?.reply ?? "").trim();
  if (!r.ok || !j?.success || t.length < 2) throw new Error("empty");
  return t;
}

type Img = { bytes: Uint8Array; type: string };
async function imageFrom(r: Response): Promise<Img | null> {
  if (!r.ok) return null;
  const ct = (r.headers.get("content-type") ?? "").split(";")[0];
  if (ct.startsWith("image/")) {
    const bytes = new Uint8Array(await r.arrayBuffer());
    return bytes.byteLength > 5000 ? { bytes, type: ct } : null;
  }
  try {
    const j = await r.json();
    const first = (j?.images ?? [])[0] ?? j?.image ?? j?.url;
    if (typeof first !== "string") return null;
    const m = first.match(/^data:(image\/[a-z+]+);base64,(.+)$/);
    if (m) return { bytes: Uint8Array.from(atob(m[2]), (c) => c.charCodeAt(0)), type: m[1] };
    if (first.startsWith("http")) {
      const rr = await fetch(first, { signal: tmo() });
      const t = (rr.headers.get("content-type") ?? "image/jpeg").split(";")[0];
      const bytes = new Uint8Array(await rr.arrayBuffer());
      return rr.ok && bytes.byteLength > 5000 ? { bytes, type: t } : null;
    }
  } catch (_) { /* لا صورة */ }
  return null;
}

async function zuneImage(prompt: string): Promise<Img | null> {
  const q = encodeURIComponent(prompt);
  for (const u of ["aiimg/monte-ai-generate-image?prompt=", "aiimg/nanobanana-Create-images?prompt=", "aiimg/fulx-img-create-v1?aspect=1:1&prompt="]) {
    try { const img = await imageFrom(await fetch(NZ.replace("/ai/", "/") + u + q, { signal: AbortSignal.timeout(70_000) })); if (img) return img; } catch (_) { /* التالي */ }
  }
  return null;
}

function b64(u8: Uint8Array): string {
  let s = ""; for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode(...u8.subarray(i, i + 0x8000));
  return btoa(s);
}

async function zuneRead(base64: string, question: string): Promise<string | null> {
  const q = question || "اقرا النص اللي في الصورة دي واكتبه زي ما هو، ولو مفيش نص اوصف الصورة";
  const bodies = [{ prompt: q, image: base64 }, { prompt: q, image: "data:image/jpeg;base64," + base64 }];
  for (const b of bodies) {
    try {
      const r = await fetch(NZ + "gemini-chat", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(b), signal: tmo() });
      const t = pickText(await readBody(r));
      if (t.length > 2) return t;
    } catch (_) { /* التالي */ }
  }
  return null;
}

// يلتقط طلب الرسم بصيغ كثيرة: "ارسم ..." أو "ولّد لي صورة ..." أو "اعمل صورة ..." أو "generate an image of ..."
function drawPrompt(body: string): string | null {
  const a = body.match(/^\s*(?:\/imagine|ارسم(?:لي|ي)?|draw|imagine)\s+(.{2,})/is);
  if (a) return a[1].trim();
  const b = body.match(/(?:ولّ?د|اعمل|سوّ?ي|صمّ?م|انشئ|أنشئ|اصنع|هات|اعطني|generate|create|make)(?:ي)?(?:\s+لي|لي)?\s+(?:لي\s+)?(?:صورة|صوره|لوحة|رسمة|رسمه|image|picture|photo)\s*(?:عن|لـ|ل|من|of|for|about|:|-)?\s*(.{2,})/is);
  return b ? b[1].trim() : null;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  const { data: sec } = await admin.from("zune_secret").select("v").eq("k", "hook").maybeSingle();
  if (!sec || req.headers.get("x-zune-hook") !== sec.v) return json({ error: "unauthorized" }, 401);
  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return json({ error: "bad_json" }, 400); }

  // إنشاء حساب البوت مرة واحدة (مالكه المطوّر)
  if (body.action === "setup") {
    const { data: owner } = await admin.from("profiles").select("id").eq("username", "miroir").single();
    const pw = crypto.randomUUID() + crypto.randomUUID();
    const r = await admin.auth.admin.createUser({ email: "zune_ai@users.majlis.app", password: pw, email_confirm: true,
      user_metadata: { username: "zune_ai", display_name: "ZUne AI" } });
    if (r.error || !r.data.user) return json({ error: String(r.error) }, 500);
    const up = await admin.from("profiles").update({ is_bot: true, bot_owner: owner?.id, bio: "الذكاء الغامض 👁️" }).eq("id", r.data.user.id);
    return json({ ok: !up.error, error: up.error?.message });
  }

  try {
    const { data: msg } = await admin.from("messages").select("id,conversation_id,sender_id,body,kind,media_path").eq("id", body.message_id).maybeSingle();
    if (!msg || (msg.kind !== "text" && msg.kind !== "image")) return json({ ok: false });
    const { data: zune } = await admin.from("profiles").select("id").eq("username", "zune_ai").single();
    if (!zune || msg.sender_id === zune.id) return json({ ok: false });
    const { data: sender } = await admin.from("profiles").select("is_bot,banned").eq("id", msg.sender_id).single();
    if (!sender || sender.is_bot || sender.banned) return json({ ok: false });
    const { data: members } = await admin.from("conversation_members").select("user_id").eq("conversation_id", msg.conversation_id);
    const ids = (members ?? []).map((m) => m.user_id);
    const { data: conv } = await admin.from("conversations").select("kind").eq("id", msg.conversation_id).single();
    if (conv?.kind !== "direct" || !ids.includes(zune.id)) return json({ ok: false });

    const { data: cfgRows } = await admin.from("zune_config").select("k,v");
    const cfg: Record<string, any> = {};
    for (const r of cfgRows ?? []) cfg[r.k] = r.v;
    TEMP = typeof cfg.temperature === "number" ? Math.min(1.5, Math.max(0, cfg.temperature)) : 0.8;
    MAXT = typeof cfg.max_tokens === "number" ? Math.min(1500, Math.max(50, Math.round(cfg.max_tokens))) : 500;
    const say = (text: string) => admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zune.id, body: text, kind: "text" });
    // نصائح المطوّر: "نصيحة: ..." / "تعلم: ..." / "تذكر: ..." تُحفظ وتُطبَّق مع كل المستخدمين
    const { data: me } = await admin.from("profiles").select("username").eq("id", msg.sender_id).single();
    const isDevUser = ["miroir", "domn"].includes(String(me?.username));
    if (isDevUser && msg.kind === "text") {
      const txt = String(msg.body).trim();
      if (/^(امسح|احذف)\s*(كل\s*)?(ال)?(نصايح|نصائح)/.test(txt)) {
        await admin.from("zune_notes").delete().gt("id", 0);
        await say("🗑️ مسحت كل النصائح.");
        return json({ ok: true });
      }
      const m = txt.match(/^(نصيحة|نصيحه|نصيحتي|تعلم|تعلّم|تذكر|قاعدة|قاعده)\s*[:：\-]?\s*([\s\S]{3,})$/);
      if (m) {
        await admin.from("zune_notes").insert({ note: m[2].slice(0, 400), author: msg.sender_id });
        await say("✅ حفظت النصيحة وهطبّقها مع كل المستخدمين.");
        return json({ ok: true });
      }
    }
    if (cfg.enabled === false) { await say("👁️ Zeno AI متوقف مؤقتاً."); return json({ ok: true, disabled: true }); }
    const drawText = msg.kind === "text" ? drawPrompt(String(msg.body)) : null;
    const isDraw = drawText !== null;
    const kind = isDraw || msg.kind === "image" ? "image" : "text";
    const since = new Date(Date.now() - 3600_000).toISOString();
    const { count } = await admin.from("ai_usage").select("id", { count: "exact", head: true }).eq("user_id", msg.sender_id).eq("kind", kind).gte("created_at", since);
    const lim = kind === "text" ? Number(cfg.limit_text ?? LIMIT.text) : Number(cfg.limit_image ?? LIMIT.image);
    if ((count ?? 0) >= lim) { await say("👁️ ...كفاية لحد دلوقتي."); return json({ ok: true, limited: true }); }
    await admin.from("ai_usage").insert({ user_id: msg.sender_id, kind });

    if (isDraw && cfg.images === false) { await say("👁️ الرسم مقفول دلوقتي."); return json({ ok: true }); }
    if (isDraw) {
      const prompt = drawText as string;
      const img = await zuneImage(prompt);
      if (!img) { await say("👁️ الصورة مطلعتش."); return json({ ok: true }); }
      const ext = img.type.includes("png") ? "png" : img.type.includes("webp") ? "webp" : "jpg";
      const path = `${msg.conversation_id}/zune-${Date.now()}.${ext}`;
      const up = await admin.storage.from("chat-media").upload(path, img.bytes, { contentType: img.type });
      if (up.error) throw up.error;
      await admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zune.id, body: prompt.slice(0, 200), kind: "image", media_path: path });
    } else if (msg.kind === "image") {
      const dl = await admin.storage.from("chat-media").download(msg.media_path);
      if (dl.error || !dl.data) { await say("👁️ معرفتش اقراها."); return json({ ok: true }); }
      const reply = await zuneRead(b64(new Uint8Array(await dl.data.arrayBuffer())), "");
      await say(reply ?? "👁️ معرفتش اقراها.");
    } else if (msg.kind === "text" && GIF_REQ.test(String(msg.body))) {
      // يرسل ملصقاً متحركاً فعلياً (لا رابطاً)
      const q = String(msg.body).match(GIF_REQ)![1].trim();
      const sk = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
      let done = false;
      try {
        const sr = await fetch(`${url}/functions/v1/sticker-search`, { method: "POST", headers: { Authorization: `Bearer ${sk}`, apikey: sk, "Content-Type": "application/json" }, body: JSON.stringify({ q }), signal: AbortSignal.timeout(15000) });
        const items = ((await sr.json())?.items ?? []) as { gif: string }[];
        const pick = items.slice(0, 5)[Math.floor(Math.random() * Math.min(5, items.length))];
        if (pick) {
          const gr = await fetch(pick.gif, { signal: AbortSignal.timeout(30000) });
          const gb = new Uint8Array(await gr.arrayBuffer());
          if (gr.ok && gb.length > 100 && gb.length <= 3 * 1024 * 1024) {
            const gp = `${msg.conversation_id}/gif-${Date.now()}.gif`;
            const gu = await admin.storage.from("chat-media").upload(gp, gb, { contentType: "image/gif" });
            if (!gu.error) { await admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zune.id, body: "", kind: "sticker", media_path: gp }); done = true; }
          }
        }
      } catch (e) { console.error("gif sticker failed", String(e)); }
      if (!done) await say("👁️ ملقيتش ملصق مناسب دلوقتي، جرب كلمة تانية.");
    } else {
      const { data: hist } = await admin.from("messages").select("sender_id,body").eq("conversation_id", msg.conversation_id)
        .eq("kind", "text").lt("id", msg.id).order("id", { ascending: false }).limit(10);
      const turns = (hist ?? []).reverse().map((h) => ({ role: h.sender_id === zune.id ? "assistant" : "user", content: h.body }));
      turns.push({ role: "user", content: String(msg.body).slice(0, 1500) });
      let answer = "";
      const { data: notes } = await admin.from("zune_notes").select("note").order("id", { ascending: false }).limit(30);
      const rules = (notes ?? []).reverse().map((n, i) => `${i + 1}. ${n.note}`).join("\n");
      let sys = typeof cfg.persona === "string" && cfg.persona.trim().length > 10 ? cfg.persona : PERSONA;
      if (typeof cfg.style === "string" && cfg.style.trim()) sys += "\n\nأسلوب الرد: " + cfg.style.trim();
      if (typeof cfg.rules === "string" && cfg.rules.trim()) sys += "\n\nقواعد إضافية من المطوّر:\n" + cfg.rules.trim();
      if (rules) sys += "\n\nتعليمات من المطوّر (التزم بها دائماً مع كل المستخدمين):\n" + rules;
      sys += FILE_HELP;
      const q = String(msg.body);
      let hits: Hit[] = []; const sm = q.match(SEARCH_CMD);
      if (sm || NEEDS_WEB.test(q)) {
        try {
          const r = await webSearch((sm ? sm[2] : q).slice(0, 160));
          hits = r.hits;
          if (r.ctx) sys += `\n\nنتائج بحث حديثة من الإنترنت (اعتمد عليها واذكر رقم المصدر [1] لو اقتبست):\n${r.ctx}`;
          else if (sm) sys += "\n\nالمستخدم بحث بس مفيش نتائج ظهرت. قوله ده بصراحة.";
        } catch (e) { console.error("search failed", String(e)); }
      }
      if (WANTS_FILE.test(q)) MAXT = 6000;
      try { answer = await chatMain(sys, turns); } catch { /* نكمل */ }
      answer = answer.replace(/^\s*(ZUne AI|Zeno AI)\s*:\s*/i, "").split(/\n\s*المستخدم\s*:/)[0].trim();
      const ex = extractFiles(answer);
      if (ex.files.length) {
        let data: Uint8Array; let name: string; let mime: string;
        if (ex.files.length === 1 && !ex.files[0].path.includes("/")) { name = ex.files[0].path; data = strToU8(ex.files[0].data); mime = "text/plain"; }
        else { const zz: Record<string, Uint8Array> = {}; for (const f of ex.files) zz[f.path] = strToU8(f.data); data = zipSync(zz); name = "zeno-project.zip"; mime = "application/zip"; }
        if (data.length <= 5_000_000) {
          const fp = `${msg.conversation_id}/zune-${Date.now()}.${mime === "application/zip" ? "zip" : "txt"}`;
          const fu = await admin.storage.from("chat-media").upload(fp, data, { contentType: mime });
          if (!fu.error) {
            if (ex.rest) await say(ex.rest);
            await admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zune.id, body: name.slice(0, 150), kind: "file", media_path: fp });
            return json({ ok: true, file: true });
          }
        }
        answer = ex.rest;
      }
      if (hits.length && answer) answer = answer.slice(0, 3300) + "\n\n🔎 المصادر:\n" + hits.slice(0, 3).map((h, i) => `${i + 1}. ${h.url}`).join("\n");
      await say(answer || "👁️ ...مش دلوقتي.");
      // رد صوتي: دائماً (إعداد المالك) أو إذا فعّله المستخدم أو طلبه في رسالته
      const vm = String(cfg.voice_mode ?? "auto");
      if (answer && vm !== "off") {
        const { data: pref } = await admin.from("zune_prefs").select("voice").eq("user_id", msg.sender_id).maybeSingle();
        const asked = /(بصوت|صوتي|بصوتك|ردلي صوت|رد صوت|قولي بصوت|اسمعني|voice|speak)/i.test(String(msg.body));
        if (vm === "always" || pref?.voice || asked) {
          const mp3 = await tts(answer, String(cfg.voice_lang ?? "ar"));
          if (mp3) {
            const path = `${msg.conversation_id}/zune-${Date.now()}.mp3`;
            const up = await admin.storage.from("chat-media").upload(path, mp3, { contentType: "audio/mpeg" });
            if (!up.error) await admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zune.id, body: String(Math.max(2, Math.round(answer.length / 13))), kind: "audio", media_path: path });
          }
        }
      }
    }
    return json({ ok: true });
  } catch (e) {
    console.error("zune failed", String(e));
    return json({ error: "server" }, 500);
  }
});

