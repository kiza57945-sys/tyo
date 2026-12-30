// Mind: دردشة مع مسار تفكير + توليد صور + "تدريب" (معرفة المستخدم + تعليمات) — لكل جهاز owner خاص به.
import { createClient } from "npm:@supabase/supabase-js@2";

const url = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const json = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { "Content-Type": "application/json" } });
const NZ = "https://api.nezuko-wa.web.id/api/ai/";
const tmo = (ms = 50_000) => AbortSignal.timeout(ms);
const OVH = "https://oai.endpoints.kepler.ai.cloud.ovh.net/v1";
const LIM = { chat: 40, image: 8, items: 300 };

type Turn = { role: string; content: string };

const BASE =
  "أنت «Mind»، مساعد ذكي يجيب بدقة وبأسلوب واضح. اللغة الافتراضية العربية البسيطة، وتجيب بلغة السائل. " +
  "لا تخترع معلومات: إن لم تكن متأكداً قل ذلك. إن وُجدت «معرفة المستخدم» أدناه واتصلت بالسؤال فاعتمد عليها أولاً واذكر أنك استندت إليها.";

const FORMAT =
  "\n\nصيغة الرد إلزامية: ابدأ بـ <think> ثم فكّر بخطوات مرقمة قصيرة (فهم السؤال، ما أعرفه، التحقق، الخلاصة) ثم أغلق </think> " +
  "ثم اكتب الجواب النهائي فقط بعده. لا تكتب شيئاً قبل <think>.";

async function oai(base: string, model: string, system: string, turns: Turn[], key?: string): Promise<string> {
  const r = await fetch(base + "/chat/completions", {
    method: "POST", signal: tmo(),
    headers: { "Content-Type": "application/json", ...(key ? { Authorization: `Bearer ${key}` } : {}) },
    body: JSON.stringify({ model, messages: [{ role: "system", content: system }, ...turns], max_tokens: 3500, temperature: 0.5 }),
  });
  if (!r.ok) throw new Error("http " + r.status);
  const msg = (await r.json())?.choices?.[0]?.message;
  const t = String(msg?.content ?? "").trim();
  if (t.length < 2) throw new Error("empty");
  const rs = String(msg?.reasoning ?? msg?.reasoning_content ?? "").trim();
  // نماذج الاستدلال تعيد تفكيرها الحقيقي في حقل مستقل: ندمجه إن لم يكتب النموذج وسم التفكير بنفسه
  return rs && !/<(think|thinking|reasoning)>/i.test(t) ? `<think>${rs.slice(0, 1800)}</think>${t}` : t;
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

function split(raw: string): { thinking: string; answer: string } {
  const t = raw.replace(/\r/g, "");
  const m = t.match(/<(think|thinking|reasoning)>([\s\S]*?)<\/\1>/i);
  if (m) return { thinking: m[2].trim(), answer: t.replace(m[0], "").trim() };
  const o = t.match(/<(?:think|thinking|reasoning)>/i); // لم يُغلق: ما بعده تفكير بلا جواب
  if (o) return { thinking: t.slice((o.index ?? 0) + o[0].length).trim(), answer: "" };
  return { thinking: "", answer: t.trim() };
}

const words = (q: string) => [...new Set((q.match(/[\p{L}\p{N}]{2,}/gu) ?? []).map((w) => w.toLowerCase()))].slice(0, 12);

async function search(owner: string, q: string, n = 5) {
  const w = words(q);
  if (!w.length) return [];
  const { data } = await admin.rpc("mind_search", { p_owner: owner, p_q: w.join(" | "), p_n: n });
  return (data ?? []) as { id: string; kind: string; title: string; content: string }[];
}

async function rate(owner: string, kind: "chat" | "image"): Promise<boolean> {
  const since = new Date(Date.now() - 3600_000).toISOString();
  const { count } = await admin.from("mind_log").select("*", { count: "exact", head: true }).eq("owner", owner).eq("kind", kind).gte("at", since);
  if ((count ?? 0) >= LIM[kind]) return false;
  await admin.from("mind_log").insert({ owner, kind });
  return true;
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
  const q = encodeURIComponent(prompt);
  const tries = [
    `https://image.pollinations.ai/prompt/${q}?width=768&height=768&nologo=true&model=flux`,
    NZ.replace("/ai/", "/") + "aiimg/monte-ai-generate-image?prompt=" + q,
    NZ.replace("/ai/", "/") + "aiimg/nanobanana-Create-images?prompt=" + q,
  ];
  for (const u of tries) {
    try {
      const r = await fetch(u, { signal: tmo(70_000) });
      if (!r.ok) continue;
      const ct = (r.headers.get("content-type") ?? "").split(";")[0];
      if (ct.startsWith("image/")) {
        const bytes = new Uint8Array(await r.arrayBuffer());
        if (bytes.byteLength > 5000) return { bytes, type: ct };
      } else {
        const j = await r.json();
        const f = (j?.images ?? [])[0] ?? j?.image ?? j?.url;
        if (typeof f === "string") {
          const m = f.match(/^data:(image\/[a-z+]+);base64,(.+)$/);
          if (m) return { bytes: Uint8Array.from(atob(m[2]), (c) => c.charCodeAt(0)), type: m[1] };
          if (f.startsWith("http")) {
            const rr = await fetch(f, { signal: tmo() });
            const bytes = new Uint8Array(await rr.arrayBuffer());
            if (rr.ok && bytes.byteLength > 5000) return { bytes, type: (rr.headers.get("content-type") ?? "image/jpeg").split(";")[0] };
          }
        }
      }
    } catch (_) { /* التالي */ }
  }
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
      const [{ data: prof }, hits] = await Promise.all([
        admin.from("mind_profile").select("instructions").eq("owner", owner).maybeSingle(),
        search(owner, q.content),
      ]);
      let sys = BASE;
      if (prof?.instructions) sys += "\n\nتعليمات المستخدم لك (التزم بها):\n" + prof.instructions.slice(0, 2000);
      if (hits.length) {
        sys += "\n\nمعرفة المستخدم (مقتطفات مرتبطة):\n" + hits.map((h, i) =>
          `[${i + 1}] (${h.kind === "qa" ? "سؤال/جواب معلَّم" : h.title || "ملاحظة"}) ${h.content.slice(0, 900)}`).join("\n");
      }
      const raw = await llm(sys + FORMAT, msgs);
      let { thinking, answer } = split(raw);
      if (!answer) { // أُغلق الرد قبل الجواب: اطلب الجواب مباشرة
        answer = split(await llm(sys, msgs)).answer || "تعذّر توليد جواب، أعد المحاولة.";
      }
      return json({ thinking, answer, used: hits.map((h) => ({ id: h.id, title: h.title || (h.kind === "qa" ? "سؤال معلَّم" : "ملاحظة") })) });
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

    if (act === "list") {
      const { data } = await admin.from("mind_items").select("grp,kind,title,content,created_at").eq("owner", owner).order("created_at", { ascending: false }).limit(400);
      const map = new Map<string, any>();
      for (const r of data ?? []) {
        const g = map.get(r.grp);
        if (g) g.chunks++;
        else map.set(r.grp, { grp: r.grp, kind: r.kind, title: String(r.title).replace(/ \(\d+\/\d+\)$/, ""), preview: String(r.content).slice(0, 80), chunks: 1, created_at: r.created_at });
      }
      const { data: prof } = await admin.from("mind_profile").select("instructions").eq("owner", owner).maybeSingle();
      return json({ items: [...map.values()], instructions: prof?.instructions ?? "" });
    }

    if (act === "delete") {
      const grp = String(b.grp ?? "");
      if (!/^[0-9a-f-]{36}$/.test(grp)) return json({ error: "bad_grp" }, 400);
      await admin.from("mind_items").delete().eq("owner", owner).eq("grp", grp);
      return json({ ok: true });
    }

    if (act === "instructions") {
      const ins = String(b.instructions ?? "").slice(0, 2000);
      await admin.from("mind_profile").upsert({ owner, instructions: ins, updated_at: new Date().toISOString() });
      return json({ ok: true });
    }
    return json({ error: "unknown_action" }, 400);
  } catch (e) {
    return json({ error: "server", message: "حدث خطأ مؤقت، أعد المحاولة" , detail: String((e as Error).message ?? e).slice(0, 300) }, 500);
  }
});
