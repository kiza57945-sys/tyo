// اختبار ذاتي: خادم وهمي يحاكي Supabase، ويشغّل example-bot.mjs الحقيقي أمامه.
//   node test-bot.mjs
import http from "node:http";
import { spawn } from "node:child_process";

const jwt = (sub) => ["e30", Buffer.from(JSON.stringify({ sub })).toString("base64url"), "sig"].join(".");
const messages = []; // {id, conversation_id, sender_id, body, profiles}
let nextId = 1;
let loginCount = 0, refreshCount = 0, fail401Once = true, expiresIn = 3600;
const users = { u1: { username: "sara", display_name: "سارة", is_bot: false }, b2: { username: "other_bot", display_name: "بوت آخر", is_bot: true } };

function add(sender, body, conv = "c1") {
  messages.push({ id: nextId++, conversation_id: conv, sender_id: sender, body, profiles: users[sender] ?? { username: "helper_bot", display_name: "مساعد", is_bot: true } });
}

const server = http.createServer((req, res) => {
  let raw = ""; req.on("data", (c) => (raw += c));
  req.on("end", () => {
    const u = new URL(req.url, "http://x");
    const body = raw ? JSON.parse(raw) : {};
    const out = (code, data) => { res.writeHead(code, { "Content-Type": "application/json" }); res.end(JSON.stringify(data)); };
    if (u.pathname === "/auth/v1/token") {
      if (u.searchParams.get("grant_type") === "password") {
        if (body.email !== "helper_bot@users.majlis.app" || body.password !== "good-token") return out(400, { error: "invalid_grant" });
        loginCount++;
        return out(200, { access_token: jwt("bot-1"), refresh_token: "r" + loginCount, expires_in: expiresIn });
      }
      refreshCount++;
      return out(200, { access_token: jwt("bot-1"), refresh_token: "rr", expires_in: expiresIn });
    }
    if (u.pathname === "/rest/v1/profiles") return out(200, [{ id: "bot-1", username: "helper_bot", display_name: "مساعد", is_bot: true }]);
    if (u.pathname === "/rest/v1/messages" && req.method === "GET") {
      const gt = Number((u.searchParams.get("id") ?? "gt.0").slice(3));
      if (u.searchParams.get("select") === "id") return out(200, messages.length ? [{ id: messages.at(-1).id }] : []);
      return out(200, messages.filter((m) => m.id > gt).slice(0, 100));
    }
    if (u.pathname === "/rest/v1/messages" && req.method === "POST") {
      if (fail401Once && body.body === "pong") { fail401Once = false; return out(401, { message: "JWT expired" }); }
      add("bot-1", body.body, body.conversation_id);
      return out(201, null);
    }
    out(404, {});
  });
});

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const botReplies = () => messages.filter((m) => m.sender_id === "bot-1").map((m) => m.body);
let failed = 0;
const check = (name, cond) => { console.log((cond ? "  ✓ " : "  ✗ ") + name); if (!cond) failed++; };

await new Promise((r) => server.listen(0, r));
const url = `http://127.0.0.1:${server.address().port}`;

// رسالة قديمة قبل التشغيل يجب ألا يُرد عليها
add("u1", "/ping");

// 1) مفتاح خاطئ
const bad = spawn("node", ["example-bot.mjs"], { env: { ...process.env, MAJLIS_USER: "helper_bot", MAJLIS_TOKEN: "wrong", MAJLIS_URL: url } });
let badOut = ""; bad.stdout.on("data", (d) => (badOut += d)); bad.stderr.on("data", (d) => (badOut += d));
const badCode = await new Promise((r) => bad.on("exit", r));
check("مفتاح خاطئ: يخرج برسالة واضحة", badCode === 1 && badOut.includes("فشل الدخول"));

// 2) تشغيل سليم
const bot = spawn("node", ["example-bot.mjs"], { env: { ...process.env, MAJLIS_USER: "helper_bot", MAJLIS_TOKEN: "good-token", MAJLIS_URL: url, MAJLIS_POLL_MS: "40" } });
let logs = ""; bot.stdout.on("data", (d) => (logs += d)); bot.stderr.on("data", (d) => (logs += d));
await sleep(600);
check("يبدأ ويعرض الأوامر", logs.includes("يعمل") && logs.includes("/ping"));
check("لا يرد على الرسائل القديمة قبل التشغيل", botReplies().length === 0);

add("u1", "/ping");
await sleep(500);
check("/ping → pong (ويتعافى من انتهاء الجلسة 401)", botReplies().includes("pong") && loginCount >= 2);

add("u1", "/echo مرحبا بكم جميعاً"); await sleep(300);
check("/echo يعيد النص", botReplies().includes("مرحبا بكم جميعاً"));
add("u1", "/dice"); await sleep(300);
check("/dice يرد برقم", botReplies().some((b) => /^🎲 [1-6]$/.test(b)));
add("u1", "/مساعدة"); await sleep(300);
check("أمر عربي /مساعدة", botReplies().some((b) => b.includes("الأوامر المتاحة")));
add("u1", "/choose شاي قهوة"); await sleep(300);
check("/choose يختار من الخيارات", botReplies().some((b) => /^اخترت لك: (شاي|قهوة)$/.test(b)));
add("u1", "مرحبا"); await sleep(300);
check("رد على رسالة عادية (onText)", botReplies().some((b) => b.includes("أهلاً وسهلاً")));

const before = botReplies().length;
add("u1", "/ping@other_bot"); add("u1", "/unknowncmd"); add("u1", "كلام عادي لا يهمه");
add("b2", "/ping"); // من بوت آخر
await sleep(500);
check("يتجاهل: أمراً موجهاً لبوت آخر، وأمراً مجهولاً، وكلاماً عادياً، ورسائل البوتات", botReplies().length === before);

add("u1", "/ping@helper_bot"); await sleep(300);
check("/ping@اسم_البوت يعمل في المجموعات", botReplies().filter((b) => b === "pong").length >= 2);

bot.kill();
server.close();
console.log(failed === 0 ? "\nنجحت كل الاختبارات" : `\nفشل ${failed} اختبار`);
process.exit(failed === 0 ? 0 : 1);
