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
    method: "POST", headers: { "Content-Type": "application/json" }, signal: AbortSignal.timeout(45_000),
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
    body: JSON.stringify({ model, messages, max_tokens: 700, temperature: 0.4 }), signal: AbortSignal.timeout(45_000),
  });
  if (!r.ok) throw new Error(`text ${r.status}`);
  const t = (await r.json())?.choices?.[0]?.message?.content;
  if (!t) throw new Error("empty");
  return String(t).replace(/<think>[\s\S]*?<\/think>/g, "").trim();
}
async function ai(messages: Msg[]): Promise<string> {
  const chain: (() => Promise<string>)[] = [() => nezuko(messages)];
  const g = Deno.env.get("GROQ_API_KEY");
  if (g) chain.push(() => chat("https://api.groq.com/openai/v1", g, Deno.env.get("GROQ_MODEL") ?? "llama-3.3-70b-versatile", messages));
  chain.push(() => chat("https://oai.endpoints.kepler.ai.cloud.ovh.net/v1", undefined, "Meta-Llama-3_3-70B-Instruct", messages));
  let last: unknown = new Error("none");
  for (const f of chain) { try { return await f(); } catch (e) { last = e; } }
  throw last;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
  try {
    const jwt = (req.headers.get("authorization") ?? "").replace(/^Bearer /i, "");
    const { data: ud } = await admin.auth.getUser(jwt);
    const uid = ud?.user?.id;
    if (!uid) return json({ error: "unauthorized" }, 401);
    const { action, conversation_id, text, to } = await req.json();
    const { data: me } = await admin.from("profiles").select("banned").eq("id", uid).single();
    if (me?.banned) return json({ error: "banned" }, 403);

    const since = new Date(Date.now() - 3600_000).toISOString();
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
