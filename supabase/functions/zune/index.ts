// ZUne AI: بوت دردشة/رسم/قراءة صور داخل ZenoChat (نسخة Deno من server.js).
// يُستدعى من قاعدة البيانات (trigger + pg_net) برأس x-zune-hook السري، لا من العميل.
import { createClient } from "npm:@supabase/supabase-js@2";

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
    body: JSON.stringify({ model, messages: [{ role: "system", content: system }, ...turns], max_tokens: 500, temperature: 0.8 }),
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
    body: JSON.stringify({ system, messages: turns, temperature: 0.8, max_tokens: 500 }),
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
    const drawText = msg.kind === "text" ? drawPrompt(String(msg.body)) : null;
    const isDraw = drawText !== null;
    const kind = isDraw || msg.kind === "image" ? "image" : "text";
    const since = new Date(Date.now() - 3600_000).toISOString();
    const { count } = await admin.from("ai_usage").select("id", { count: "exact", head: true }).eq("user_id", msg.sender_id).eq("kind", kind).gte("created_at", since);
    if ((count ?? 0) >= LIMIT[kind as "text" | "image"]) { await say("👁️ ...كفاية لحد دلوقتي."); return json({ ok: true, limited: true }); }
    await admin.from("ai_usage").insert({ user_id: msg.sender_id, kind });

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
    } else {
      const { data: hist } = await admin.from("messages").select("sender_id,body").eq("conversation_id", msg.conversation_id)
        .eq("kind", "text").lt("id", msg.id).order("id", { ascending: false }).limit(10);
      const turns = (hist ?? []).reverse().map((h) => ({ role: h.sender_id === zune.id ? "assistant" : "user", content: h.body }));
      turns.push({ role: "user", content: String(msg.body).slice(0, 1500) });
      let answer = "";
      const { data: notes } = await admin.from("zune_notes").select("note").order("id", { ascending: false }).limit(30);
      const rules = (notes ?? []).reverse().map((n, i) => `${i + 1}. ${n.note}`).join("\n");
      const sys = rules ? PERSONA + "\n\nتعليمات من المطوّر (التزم بها دائماً مع كل المستخدمين):\n" + rules : PERSONA;
      try { answer = await chatMain(sys, turns); } catch { /* نكمل */ }
      answer = answer.replace(/^\s*(ZUne AI|Zeno AI)\s*:\s*/i, "").split(/\n\s*المستخدم\s*:/)[0].trim();
      await say(answer || "👁️ ...مش دلوقتي.");
    }
    return json({ ok: true });
  } catch (e) {
    console.error("zune failed", String(e));
    return json({ error: "server" }, 500);
  }
});
