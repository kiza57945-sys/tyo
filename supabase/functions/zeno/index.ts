// Zeno AI: يجيب على الأسئلة ويولّد الصور داخل المحادثات.
// يُستدعى من التطبيق بعد إرسال رسالة: { message_id }. المحتوى يُقرأ من قاعدة البيانات (لا يُصدَّق من العميل).
// المزوّد: Pollinations (بلا مفتاح). غيّر الدالتين textAI/imageAI لتبديله.
import { createClient } from "npm:@supabase/supabase-js@2";

const url = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, content-type, apikey, x-client-info" };
const json = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { ...CORS, "Content-Type": "application/json" } });

const LIMITS = { text: 40, image: 10 }; // لكل مستخدم في الساعة
const SYSTEM = `أنت Zeno AI، المساعد الذكي داخل تطبيق ZenoChat. أجب بنفس لغة المستخدم (العربية غالباً)، بأسلوب ودود ومختصر وواضح. إن طُلب منك رسم أو توليد صورة فاقترح استخدام الأمر /imagine متبوعاً بالوصف. لا تدّعِ قدرات لا تملكها.`;

// مفتاح اختياري يرفع حدود الخدمة المجانية: ضعه كسر باسم ZENO_API_KEY (مفتاح Pollinations المجاني من حسابك).
const API_KEY = Deno.env.get("ZENO_API_KEY");
const authHeaders = (): Record<string, string> => (API_KEY ? { Authorization: `Bearer ${API_KEY}` } : {});
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

async function textAI(messages: { role: string; content: string }[]): Promise<string> {
  // الطبقة المجانية بلا مفتاح: ردّ واحد كل 45 ثانية لكل شبكة (مشتركة بين كل المستخدمين) → ننتظر ونعيد مرة أو مرتين.
  for (let attempt = 0; attempt < 3; attempt++) {
    const r = await fetch("https://text.pollinations.ai/openai", {
      method: "POST", headers: { "Content-Type": "application/json", ...authHeaders() },
      body: JSON.stringify({ model: "openai-fast", messages }), signal: AbortSignal.timeout(60_000),
    });
    if (r.status === 402 || r.status === 429) {
      const t = await r.text();
      const wait = Math.min(46, Number(t.match(/after (\d+)s/)?.[1] ?? 20) + 1);
      console.error("text rate-limited, waiting", wait);
      if (attempt < 2) { await sleep(wait * 1000); continue; }
      throw new Error("rate_limited");
    }
    if (!r.ok) throw new Error("text " + r.status);
    const d = await r.json();
    const t = d?.choices?.[0]?.message?.content;
    if (!t) throw new Error("empty");
    return String(t).trim().slice(0, 3800);
  }
  throw new Error("unreachable");
}

async function imageAI(prompt: string): Promise<Uint8Array> {
  const seed = Math.floor(Math.random() * 1e9);
  const u = `https://image.pollinations.ai/prompt/${encodeURIComponent(prompt.slice(0, 600))}?width=768&height=768&nologo=true&seed=${seed}`;
  const r = await fetch(u, { headers: authHeaders(), signal: AbortSignal.timeout(110_000) });
  if (!r.ok) throw new Error("image " + r.status);
  const ct = r.headers.get("content-type") ?? "";
  if (!ct.startsWith("image/")) throw new Error("not image");
  const b = new Uint8Array(await r.arrayBuffer());
  if (b.length < 2000 || b.length > 4_500_000) throw new Error("bad size");
  return b;
}

const IMAGINE = /^\s*(?:@zeno(?:_ai)?\s+)?\/?(imagine|ارسم|صورة|صوره)\s+([\s\S]+)/i;
const STICKER = /^\s*(?:@zeno(?:_ai)?\s+)?\/?(sticker|ملصق)\s+([\s\S]+)/i;
const ASK = /^\s*(?:@zeno(?:_ai)?|\/zeno)\s*([\s\S]*)/i;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
  try {
    const jwt = (req.headers.get("authorization") ?? "").replace(/^Bearer /i, "");
    const { data: ud } = await admin.auth.getUser(jwt);
    const uid = ud?.user?.id;
    if (!uid) return json({ error: "unauthorized" }, 401);
    const { message_id } = await req.json();

    const { data: msg } = await admin.from("messages").select("id,conversation_id,sender_id,body,kind").eq("id", message_id).maybeSingle();
    if (!msg || msg.sender_id !== uid || msg.kind !== "text") return json({ ok: false, reason: "not_applicable" });
    const { data: me } = await admin.from("profiles").select("banned").eq("id", uid).single();
    if (me?.banned) return json({ error: "banned" }, 403);
    const { data: zeno } = await admin.from("profiles").select("id").eq("username", "zeno_ai").single();
    if (!zeno) return json({ error: "zeno missing" }, 500);

    const { data: members } = await admin.from("conversation_members").select("user_id").eq("conversation_id", msg.conversation_id);
    const ids = (members ?? []).map((m) => m.user_id);
    if (!ids.includes(uid)) return json({ error: "forbidden" }, 403);
    const { data: conv } = await admin.from("conversations").select("kind").eq("id", msg.conversation_id).single();
    const direct = conv?.kind === "direct" && ids.includes(zeno.id);

    const body: string = msg.body;
    const say = async (text: string) => { await admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zeno.id, body: text, kind: "text" }); };

    let mode: "image" | "sticker" | "text" | null = null; let prompt = "";
    let m: RegExpMatchArray | null;
    if ((m = body.match(STICKER))) { mode = "sticker"; prompt = m[2]; }
    else if ((m = body.match(IMAGINE))) { mode = "image"; prompt = m[2]; }
    else if ((m = body.match(ASK))) { mode = "text"; prompt = m[1] || "مرحباً"; }
    else if (direct) { mode = "text"; prompt = body; }
    if (!mode) return json({ ok: false, reason: "not_for_zeno" });

    // حد الاستخدام
    const since = new Date(Date.now() - 3600_000).toISOString();
    const kind = mode === "text" ? "text" : "image";
    const { count } = await admin.from("ai_usage").select("id", { count: "exact", head: true }).eq("user_id", uid).eq("kind", kind).gte("created_at", since);
    if ((count ?? 0) >= LIMITS[kind]) {
      await say(kind === "text" ? "وصلت للحد المسموح من الأسئلة هذه الساعة. جرّب بعد قليل ⏳" : "وصلت للحد المسموح من الصور هذه الساعة. جرّب بعد قليل ⏳");
      return json({ ok: true, limited: true });
    }
    await admin.from("ai_usage").insert({ user_id: uid, kind });

    try {
      if (mode === "text") {
        const { data: hist } = await admin.from("messages").select("sender_id,body,kind,profiles(display_name)")
          .eq("conversation_id", msg.conversation_id).eq("kind", "text").lte("id", msg.id).order("id", { ascending: false }).limit(12);
        const msgs = (hist ?? []).reverse().map((h: any) => h.sender_id === zeno.id
          ? { role: "assistant", content: h.body }
          : { role: "user", content: (conv?.kind === "direct" ? "" : `${h.profiles?.display_name ?? "مستخدم"}: `) + h.body.replace(ASK, "$1") });
        // آخر رسالة هي سؤال المستخدم الحالي
        msgs[msgs.length - 1] = { role: "user", content: prompt };
        await say(await textAI([{ role: "system", content: SYSTEM }, ...msgs]));
      } else {
        const full = mode === "sticker"
          ? `${prompt}, cute die-cut sticker, thick white outline, flat vector illustration, plain background`
          : prompt;
        const img = await imageAI(full);
        const path = `${msg.conversation_id}/zeno-${Date.now()}.jpg`;
        const up = await admin.storage.from("chat-media").upload(path, img, { contentType: "image/jpeg" });
        if (up.error) throw up.error;
        await admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zeno.id, body: prompt.slice(0, 200), kind: mode === "sticker" ? "sticker" : "image", media_path: path });
      }
    } catch (e) {
      console.error("zeno failed", String(e));
      await say(String(e).includes("rate_limited")
        ? "الخدمة المجانية مزدحمة الآن، أعد المحاولة بعد دقيقة 🙏"
        : "تعذّر تنفيذ الطلب الآن، جرّب مرة أخرى بعد قليل 🙏");
    }
    return json({ ok: true });
  } catch (e) {
    console.error(e);
    return json({ error: "server" }, 500);
  }
});
