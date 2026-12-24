import { runAizen } from "./aizen-glue.js";
// تشغيل قوالب البوتات على الخادم (xo / decor / marid). لا يُنفّذ أي كود من المستخدمين: قوالب جاهزة فقط.
// العميل يستدعيه بعد إرسال رسالة أو ضغط زر: { message_id } أو { callback_id }.
import { createClient } from "npm:@supabase/supabase-js@2";

const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, content-type, apikey, x-client-info" };
const json = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { ...CORS, "Content-Type": "application/json" } });

type Btn = { text: string; data: string };
type Out = { body: string; buttons?: Btn[][] | null };

// ================= XO =================
const LINES = [[0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6]];
function winner(b: string[]): string | null {
  for (const [x, y, z] of LINES) if (b[x] !== "." && b[x] === b[y] && b[y] === b[z]) return b[x];
  return b.includes(".") ? null : "draw";
}
function minimax(b: string[], turn: string): number {
  const w = winner(b);
  if (w === "O") return 1; if (w === "X") return -1; if (w === "draw") return 0;
  let best = turn === "O" ? -2 : 2;
  for (let i = 0; i < 9; i++) if (b[i] === ".") {
    b[i] = turn;
    const v = minimax(b, turn === "O" ? "X" : "O");
    b[i] = ".";
    best = turn === "O" ? Math.max(best, v) : Math.min(best, v);
  }
  return best;
}
function botMove(b: string[], level: number): number {
  const free = b.map((c, i) => c === "." ? i : -1).filter((i) => i >= 0);
  if (Math.random() < level) return free[Math.floor(Math.random() * free.length)]; // أحياناً يخطئ لتكون اللعبة ممتعة
  let bestI = free[0], bestV = -2;
  for (const i of free) { b[i] = "O"; const v = minimax(b, "X"); b[i] = "."; if (v > bestV) { bestV = v; bestI = i; } }
  return bestI;
}
const SYM: Record<string, string> = { ".": "⬜", X: "❌", O: "⭕" };
function xoView(b: string[], note: string, over: boolean): Out {
  if (over) return { body: note, buttons: [...[0, 3, 6].map((r) => [0, 1, 2].map((c) => ({ text: SYM[b[r + c]], data: "xo:noop" }))), [{ text: "🔄 لعبة جديدة", data: "xo:new" }]] };
  return { body: note, buttons: [0, 3, 6].map((r) => [0, 1, 2].map((c) => ({ text: SYM[b[r + c]], data: `xo:${b.join("")}:${r + c}` }))) };
}
function xo(data: string | null): Out {
  if (data === null || data === "xo:new") return xoView(Array(9).fill("."), "❌⭕ لعبة XO ضدي. أنت ❌ وأنا ⭕. اختر خانة:", false);
  const p = data.split(":");
  if (p[1] === "noop" || p.length < 3) return { body: "" };
  const b = p[1].split("");
  const i = Number(p[2]);
  if (b.length !== 9 || !(i >= 0 && i < 9) || b[i] !== "." || winner(b)) return { body: "" };
  b[i] = "X";
  let w = winner(b);
  if (!w) { b[botMove(b, 0.15)] = "O"; w = winner(b); }
  if (w === "X") return xoView(b, "🎉 فزت! ملعب حلو", true);
  if (w === "O") return xoView(b, "😎 فزت أنا! حاول مرة أخرى", true);
  if (w === "draw") return xoView(b, "🤝 تعادل!", true);
  return xoView(b, "دورك ❌", false);
}

// ================= المارد =================
function maridView(lo: number, hi: number, g: number, t: number): Out {
  return { body: `🧞 أنا المارد! فكّر في رقم من 1 إلى 100 وأنا أخمّنه.\n\nتخميني رقم ${t}: هل رقمك ${g}؟`, buttons: [
    [{ text: "⬆️ أكبر", data: `mr:up:${lo}:${hi}:${g}:${t}` }, { text: "⬇️ أصغر", data: `mr:down:${lo}:${hi}:${g}:${t}` }],
    [{ text: "✅ صح!", data: `mr:ok:${lo}:${hi}:${g}:${t}` }]] };
}
function marid(data: string | null): Out {
  if (data === null || data === "mr:new") return maridView(1, 100, 50, 1);
  const [, act, a, b, c, d] = data.split(":");
  let lo = Number(a), hi = Number(b), g = Number(c), t = Number(d);
  if (![lo, hi, g, t].every(Number.isFinite)) return { body: "" };
  if (act === "ok") return { body: `🧞 عرفتها في ${t} محاولة! رقمك هو ${g} ✨\nلا أحد يخدع المارد 😎`, buttons: [[{ text: "🔄 مرة أخرى", data: "mr:new" }]] };
  if (act === "up") lo = g + 1; else if (act === "down") hi = g - 1; else return { body: "" };
  if (lo > hi) return { body: "🧞 تلاعبت بي! إجاباتك لا تتفق 😅", buttons: [[{ text: "🔄 مرة أخرى", data: "mr:new" }]] };
  return maridView(lo, hi, Math.floor((lo + hi) / 2), t + 1);
}

// ================= الزخرفة =================
function mapRange(s: string, up: number, low: number, dig?: number): string {
  return [...s].map((ch) => {
    const c = ch.codePointAt(0)!;
    if (c >= 65 && c <= 90) return String.fromCodePoint(up + c - 65);
    if (c >= 97 && c <= 122) return String.fromCodePoint(low + c - 97);
    if (dig && c >= 48 && c <= 57) return String.fromCodePoint(dig + c - 48);
    return ch;
  }).join("");
}
const SMALLCAPS: Record<string, string> = { a: "ᴀ", b: "ʙ", c: "ᴄ", d: "ᴅ", e: "ᴇ", f: "ꜰ", g: "ɢ", h: "ʜ", i: "ɪ", j: "ᴊ", k: "ᴋ", l: "ʟ", m: "ᴍ", n: "ɴ", o: "ᴏ", p: "ᴘ", q: "q", r: "ʀ", s: "s", t: "ᴛ", u: "ᴜ", v: "ᴠ", w: "ᴡ", x: "x", y: "ʏ", z: "ᴢ" };
const NOJOIN = new Set(["ا", "أ", "إ", "آ", "د", "ذ", "ر", "ز", "و", "ؤ", "ء", "ة", "ى"]);
function kashida(s: string): string {
  const ar = (c: string) => /[\u0621-\u064A]/.test(c);
  const cs = [...s]; let o = "";
  for (let i = 0; i < cs.length; i++) { o += cs[i]; if (ar(cs[i]) && !NOJOIN.has(cs[i]) && i + 1 < cs.length && ar(cs[i + 1])) o += "ــ"; }
  return o;
}
function decor(text: string): Out {
  const t = text.trim().slice(0, 60);
  if (!t) return { body: "✨ بوت الزخرفة\nأرسل أي نص (عربي أو إنجليزي) وسأزخرفه لك بعشرات الأشكال." };
  const k = kashida(t);
  const lines = [
    kashida(t),
    `ــــ ${k} ــــ`,
    `『 ${t} 』`,
    `ꝁ ${t} Ꝃ`.replace("ꝁ", "꜁").replace("Ꝃ", "꜂"),
    `✦•┈┈ ${t} ┈┈•✦`,
    `★彡 ${t} 彡★`,
    `❥ ${t} ❥`,
    `👑 ${t} 👑`,
    `✧･ﾟ: *✧･ﾟ:* ${t} *:･ﾟ✧*:･ﾟ✧`,
    mapRange(t, 0x1D5D4, 0x1D5EE, 0x1D7EC),
    mapRange(t, 0x1D468, 0x1D482),
    mapRange(t, 0x1D4D0, 0x1D4EA),
    mapRange(t, 0x1D56C, 0x1D586),
    mapRange(t, 0x1D670, 0x1D68A, 0x1D7F6),
    mapRange(t, 0x24B6, 0x24D0),
    mapRange(t, 0xFF21, 0xFF41, 0xFF10),
    [...t.toLowerCase()].map((c) => SMALLCAPS[c] ?? c).join(""),
    [...t].map((c) => c + "\u0336").join(""),
    [...t].map((c) => c + "\u0332").join(""),
  ];
  const uniq = [...new Set(lines.filter((l) => l && l !== t))];
  return { body: "✨ زخارف لـ «" + t + "» (انسخ ما يعجبك):\n\n" + uniq.join("\n\n") };
}

// ================= التشغيل =================
const CMD = /^\s*\/(xo|decor|marid|زخرفة|مارد)(?:@\S+)?\s*([\s\S]*)$/i;
const ALIAS: Record<string, string> = { "زخرفة": "decor", "مارد": "marid" };

function run(tpl: string, data: string | null, text: string): Out {
  if (tpl === "xo") return xo(data);
  if (tpl === "marid") return marid(data);
  return decor(text);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
  try {
    const jwt = (req.headers.get("authorization") ?? "").replace(/^Bearer /i, "");
    const { data: ud } = await admin.auth.getUser(jwt);
    const uid = ud?.user?.id;
    if (!uid) return json({ error: "unauthorized" }, 401);
    const body = await req.json().catch(() => ({}));
    const { data: me } = await admin.from("profiles").select("banned,is_bot").eq("id", uid).single();
    if (me?.banned || me?.is_bot) return json({ error: "forbidden" }, 403);

    let conv = ""; let text = ""; let cbData: string | null = null; let botId = ""; let cbMsg = 0; let tpl = ""; let msgRow: any = null;
    if (body.callback_id) {
      const { data: row } = await admin.from("bot_callbacks").select("id,message_id,conversation_id,user_id,bot_id,data,handled").eq("id", body.callback_id).maybeSingle();
      if (!row || row.user_id !== uid || row.handled) return json({ ok: false });
      const { data: bp } = await admin.from("profiles").select("id,hosted_template").eq("id", row.bot_id).maybeSingle();
      if (!bp?.hosted_template) return json({ ok: false, reason: "not_hosted" });
      await admin.from("bot_callbacks").update({ handled: true }).eq("id", row.id);
      conv = row.conversation_id; cbData = row.data; botId = bp.id; cbMsg = row.message_id; tpl = bp.hosted_template;
    } else if (body.message_id) {
      const { data: msg } = await admin.from("messages").select("id,conversation_id,sender_id,body,kind,reply_to").eq("id", body.message_id).maybeSingle();
      if (!msg || msg.sender_id !== uid || msg.kind !== "text") return json({ ok: false });
      msgRow = msg;
      conv = msg.conversation_id; text = String(msg.body);
    } else return json({ error: "bad_request" }, 400);

    const { data: mem } = await admin.from("conversation_members").select("user_id").eq("conversation_id", conv);
    const ids = (mem ?? []).map((m) => m.user_id);
    if (!ids.includes(uid)) return json({ ok: false, reason: "forbidden" }, 403);

    if (!botId) {
      const { data: bots } = await admin.from("profiles").select("id,hosted_template").in("id", ids).eq("is_bot", true).not("hosted_template", "is", null);
      if (!bots?.length) return json({ ok: false, reason: "no_hosted_bot" });
      const cm = text.match(CMD);
      const { data: c } = await admin.from("conversations").select("kind").eq("id", conv).single();
      if (cm) {
        const want = ALIAS[cm[1].toLowerCase()] ?? cm[1].toLowerCase();
        const b = bots.find((x) => x.hosted_template === want);
        if (!b) return json({ ok: false, reason: "no_such_template" });
        botId = b.id; tpl = want; text = cm[2];
      } else if (c?.kind === "direct") {
        botId = bots[0].id; tpl = bots[0].hosted_template!;
        text = text.replace(/^\s*\/(start|ابدأ)\s*/i, "");
      } else {
        const az = bots.find((x) => x.hosted_template === "aizen");
        if (az && /^\s*[./!#]\S/.test(text)) { botId = az.id; tpl = "aizen"; }
        else return json({ ok: false, reason: "not_a_command" });
      }
    }

    // تمنع الإغراق: حد أقصى 40 تفاعلاً في الدقيقة لكل مستخدم
    const since = new Date(Date.now() - 60_000).toISOString();
    const { count } = await admin.from("messages").select("id", { count: "exact", head: true }).eq("sender_id", botId).eq("conversation_id", conv).gte("created_at", since);
    if ((count ?? 0) > 40) return json({ ok: false, reason: "rate" });

    if (tpl === "aizen") {
      if (cbData !== null || !msgRow) return json({ ok: true, noop: true });
      const { data: bp2 } = await admin.from("profiles").select("username,bot_owner").eq("id", botId).single();
      const { data: ow } = bp2?.bot_owner ? await admin.from("profiles").select("username").eq("id", bp2.bot_owner).maybeSingle() : { data: null };
      const { data: sp } = await admin.from("profiles").select("id,username,display_name").eq("id", uid).single();
      await runAizen({ botId, botUsername: bp2?.username, ownerUsername: ow?.username, conversationId: conv, message: msgRow, sender: sp });
      return json({ ok: true });
    }
    const out = run(tpl, cbData, text);
    if (!out.body) return json({ ok: true, noop: true });
    if (cbData !== null && cbMsg) {
      await admin.from("messages").update({ body: out.body.slice(0, 3800), buttons: out.buttons ?? null }).eq("id", cbMsg).eq("sender_id", botId);
      return json({ ok: true, updated: cbMsg });
    }
    await admin.from("messages").insert({ conversation_id: conv, sender_id: botId, body: out.body.slice(0, 3800), kind: "text", buttons: out.buttons ?? null });
    return json({ ok: true });
  } catch (e) {
    console.error(e);
    return json({ error: "server" }, 500);
  }
});
