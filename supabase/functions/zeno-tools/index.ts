import { createClient } from "npm:@supabase/supabase-js@2";

const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, content-type, apikey, x-client-info" };
const json = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { ...CORS, "Content-Type": "application/json" } });
const LIMIT = 40;

type Msg = { role: string; content: string };

// المزوّد الأول: Zeno AI الجديد (Nezuko /api/ai/chat)
async function nezuko(messages: Msg[]): Promise<string> {
  const system = messages.filter((m) => m.role === "system").map((m) => m.content).join("\n");
  const turns = messages.filter((m) => m.role !== "system");
  const r = await fetch("https://api.nezuko-wa.web.id/api/ai/chat", {
    method: "POST", headers: { "Content-Type": "application/json" }, signal: AbortSignal.timeout(17_000),
    body: JSON.stringify({ system, messages: turns, temperature: 0.4, max_tokens: 700 }),
  });
  const j = await r.json();
  const t = String(j?.reply ?? "").trim();
  if (!r.ok || !j?.success || t.length < 2) throw new Error("nezuko empty");
  return t;
}

async function chat(base: string, key: string | undefined, model: string, messages: Msg[]): Promise<string> {
  const r = await fetch(base + "/chat/completions", {
    method: "POST", headers: { "Content-Type": "application/json", ...(key ? { Authorization: `Bearer ${key}` } : {}) },
    body: JSON.stringify({ model, messages, max_tokens: 700, temperature: 0.4 }), signal: AbortSignal.timeout(17_000),
  });
  if (!r.ok) throw new Error(`text ${r.status}`);
  const t = (await r.json())?.choices?.[0]?.message?.content;
  if (!t) throw new Error("empty");
  return String(t).replace(/<think>[\s\S]*?<\/think>/g, "").trim();
}
async function ai(messages: Msg[]): Promise<string> {
  // نسابق المزوّدين معاً ونأخذ أسرع جواب (التطبيق ينتظر 20 ثانية فقط)
  const fs: Promise<string>[] = [nezuko(messages), chat("https://oai.endpoints.kepler.ai.cloud.ovh.net/v1", undefined, "Meta-Llama-3_3-70B-Instruct", messages)];
  const g = Deno.env.get("GROQ_API_KEY");
  if (g) fs.push(chat("https://api.groq.com/openai/v1", g, Deno.env.get("GROQ_MODEL") ?? "llama-3.3-70b-versatile", messages));
  return await Promise.any(fs);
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
  } catch (_) { /* no image */ }
  return null;
}
async function genImage(prompt: string): Promise<Img | null> {
  const q = encodeURIComponent(prompt);
  const base = "https://api.nezuko-wa.web.id/api/";
  const tries = ["aiimg/monte-ai-generate-image?prompt=", "aiimg/nanobanana-Create-images?prompt=", "aiimg/fulx-img-create-v1?aspect=1:1&prompt="].map((u) =>
    fetch(base + u + q, { signal: AbortSignal.timeout(45_000) }).then(imageFrom).then((i) => { if (!i) throw new Error("none"); return i; }));
  try { return await Promise.any(tries); } catch (_) { return null; }
}
function b64(u8: Uint8Array): string {
  let s = ""; for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode(...u8.subarray(i, i + 0x8000));
  return btoa(s);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
  try {
    const jwt = (req.headers.get("authorization") ?? "").replace(/^Bearer /i, "");
    const { data: ud } = await admin.auth.getUser(jwt);
    const uid = ud?.user?.id;
    if (!uid) return json({ error: "unauthorized" }, 401);
    const { action, conversation_id, text, to, info } = await req.json();
    const { data: me } = await admin.from("profiles").select("banned").eq("id", uid).single();
    if (me?.banned) return json({ error: "banned" }, 403);

    const since = new Date(Date.now() - 3600_000).toISOString();
    if (action === "image") {
      const pr = String(text ?? "").trim().slice(0, 300);
      if (!pr) return json({ error: "empty" }, 400);
      const { count: ic } = await admin.from("ai_usage").select("id", { count: "exact", head: true }).eq("user_id", uid).eq("kind", "image").gte("created_at", since);
      if ((ic ?? 0) >= 10) return json({ error: "limit", text: "وصلت للحد المسموح هذه الساعة ⏳" }, 429);
      await admin.from("ai_usage").insert({ user_id: uid, kind: "image" });
      const img = await genImage(pr + ", high quality, centered subject");
      if (!img) return json({ error: "noimg", text: "تعذّر توليد الصورة، جرّب وصفاً آخر" }, 502);
      return json({ b64: b64(img.bytes), type: img.type });
    }
    if (action === "report") {
      const body = String(text ?? "").trim().slice(0, 1500);
      if (body.length < 5) return json({ error: "empty" }, 400);
      const { count: rc } = await admin.from("bug_reports").select("id", { count: "exact", head: true }).eq("user_id", uid).gte("created_at", since);
      if ((rc ?? 0) >= 5) return json({ error: "limit", text: "أرسلت بلاغات كثيرة، حاول لاحقاً" }, 429);
      let cat: string | null = null, sum: string | null = null, cause: string | null = null;
      try {
        const out = await ai([
          { role: "system", content: "أنت مساعد فرز بلاغات لتطبيق دردشة اسمه ZenoChat مبني بمحرك Godot وخلفية Supabase. أجب بـ JSON فقط بالشكل {\"category\":\"ui|network|messages|performance|account|media|other\",\"summary\":\"سطر واحد بالعربية\",\"cause\":\"السبب المرجّح وأين يُفحص في الكود بجملتين كحد أقصى\"} دون أي نص آخر." },
          { role: "user", content: `البلاغ: ${body}\nمعلومات الجهاز: ${JSON.stringify(info ?? {}).slice(0, 400)}` },
        ]);
        const j = JSON.parse(out.slice(out.indexOf("{"), out.lastIndexOf("}") + 1));
        cat = String(j.category ?? "").slice(0, 20) || null; sum = String(j.summary ?? "").slice(0, 200) || null; cause = String(j.cause ?? "").slice(0, 400) || null;
      } catch (_) { /* الفرز اختياري */ }
      const { data: ins } = await admin.from("bug_reports").insert({ user_id: uid, body, info: info ?? {}, ai_category: cat, ai_summary: sum, ai_cause: cause }).select("id").single();
      return json({ ok: true, id: ins?.id, category: cat, summary: sum });
    }
    const { count } = await admin.from("ai_usage").select("id", { count: "exact", head: true }).eq("user_id", uid).eq("kind", "text").gte("created_at", since);
    if ((count ?? 0) >= LIMIT) return json({ error: "limit", text: "وصلت للحد المسموح هذه الساعة ⏳" }, 429);

    let msgs: Msg[];
    if (action === "translate") {
      const t = String(text ?? "").slice(0, 2000);
      if (!t.trim()) return json({ error: "empty" }, 400);
      const lang = to === "en" ? "English" : "Arabic";
      msgs = [{ role: "system", content: `Translate the user's message to ${lang}. Output only the translation, nothing else. Keep emojis and names.` }, { role: "user", content: t }];
    } else if (action === "summarize" || action === "replies") {
      const { data: mem } = await admin.from("conversation_members").select("user_id").eq("conversation_id", conversation_id).eq("user_id", uid).maybeSingle();
      if (!mem) return json({ error: "forbidden" }, 403);
      const { data: hist } = await admin.from("messages").select("sender_id,body,kind,profiles(display_name)").eq("conversation_id", conversation_id).eq("kind", "text").order("id", { ascending: false }).limit(action === "summarize" ? 80 : 12);
      const lines = (hist ?? []).reverse().map((h: any) => `${h.sender_id === uid ? "أنا" : (h.profiles?.display_name ?? "؟")}: ${String(h.body).slice(0, 400)}`).join("\n");
      if (!lines) return json({ text: "لا توجد رسائل نصية كافية بعد." });
      msgs = action === "summarize"
        ? [{ role: "system", content: "لخّص المحادثة التالية بالعربية بإيجاز: النقاط الرئيسية، القرارات المتفق عليها، المهام أو المواعيد المذكورة ومن المسؤول عنها، وأي سؤال بلا جواب. استخدم قوائم قصيرة، بلا عناوين Markdown. لا تخترع شيئاً غير مذكور." }, { role: "user", content: lines }]
        : [{ role: "system", content: "أنت تقترح ردوداً لي (أنا) على آخر رسالة في المحادثة. أعطني 3 ردود قصيرة ومختلفة النبرة (ودّي، مختصر، جاد) بنفس لغة ولهجة المحادثة، كل رد في سطر مستقل، بلا ترقيم ولا شرح ولا علامات اقتباس." }, { role: "user", content: lines }];
    } else return json({ error: "bad action" }, 400);

    await admin.from("ai_usage").insert({ user_id: uid, kind: "text" });
    const out = (await ai(msgs)).slice(0, 3500);
    return json({ text: out });
  } catch (e) {
    console.error(String(e));
    return json({ error: "server", text: "تعذّر تنفيذ الطلب الآن، جرّب بعد قليل 🙏" }, 500);
  }
});
