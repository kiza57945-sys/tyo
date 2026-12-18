// اختبار دخان: خادم مجلس وهمي + تشغيل كل أمر مُحوَّل مرة واحدة والتحقق من أنه يرد دون انهيار.
//   node test.mjs         (الأوامر التي تحتاج إنترنت تُعلَّم "شبكة" ولا تُحسب فشلاً)
import http from "node:http";
import os from "node:os";
import path from "node:path";
import fs from "node:fs";
import { start } from "./main.mjs";

const jwt = (sub) => ["e30", Buffer.from(JSON.stringify({ sub })).toString("base64url"), "sig"].join(".");
const users = { u1: { username: "sara", display_name: "سارة", is_bot: false } };
const messages = [];
let nextId = 1;
const add = (sender, body, conv = "c1") => messages.push({ id: nextId++, conversation_id: conv, sender_id: sender, body, profiles: users[sender] ?? { username: "aizen_bot", display_name: "أيزن", is_bot: true } });

const server = http.createServer((req, res) => {
  let raw = ""; req.on("data", (c) => (raw += c));
  req.on("end", () => {
    const u = new URL(req.url, "http://x");
    const body = raw ? JSON.parse(raw) : {};
    const out = (c, d) => { res.writeHead(c, { "Content-Type": "application/json" }); res.end(JSON.stringify(d)); };
    if (u.pathname === "/auth/v1/token") return out(200, { access_token: jwt("bot-1"), refresh_token: "r", expires_in: 3600 });
    if (u.pathname === "/rest/v1/profiles") {
      const f = u.searchParams.get("username") ?? "";
      if (f.startsWith("in.")) return out(200, []);
      return out(200, [{ id: "bot-1", username: "aizen_bot", display_name: "أيزن", is_bot: true }]);
    }
    if (u.pathname === "/rest/v1/conversations") return out(200, [{ id: "c1", is_group: true, name: "اختبار" }]);
    if (u.pathname === "/rest/v1/messages" && req.method === "GET") {
      const gt = Number((u.searchParams.get("id") ?? "gt.0").slice(3));
      if (u.searchParams.get("select") === "id") return out(200, messages.length ? [{ id: messages.at(-1).id }] : []);
      return out(200, messages.filter((m) => m.id > gt).slice(0, 100));
    }
    if (u.pathname === "/rest/v1/messages" && req.method === "POST") { add("bot-1", body.body, body.conversation_id); return out(201, null); }
    out(404, {});
  });
});
await new Promise((r) => server.listen(0, r));
const url = `http://127.0.0.1:${server.address().port}`;

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), "aizen-test-"));
const quiet = () => {};
const { bot, plugins, failed, flush } = await start({
  username: "aizen_bot", token: "t", url, key: "k", pollMs: 30, owners: "sara", dataDir, log: quiet,
});

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const bots = () => messages.filter((m) => m.sender_id === "bot-1");
async function say(text, wait = 1500) {
  const before = bots().length;
  add("u1", text);
  const t0 = Date.now();
  let last = before, lastChange = Date.now();
  while (Date.now() - t0 < wait + 4000) {
    await sleep(60);
    const n = bots().length;
    if (n !== last) { last = n; lastChange = Date.now(); }
    if (n > before && Date.now() - lastChange > 400) break;
    if (n === before && Date.now() - t0 > wait) break;
  }
  return bots().slice(before).map((m) => m.body);
}

let bad = 0;
const check = (name, cond, extra = "") => { console.log((cond ? "  ✓ " : "  ✗ ") + name + extra); if (!cond) bad++; };

console.log(`\nتحميل: ${plugins.length} إضافة، فشل تحميل ${failed.length}`);
for (const f of failed) console.log("   ✗", f.file, f.error);
check("كل الإضافات تُحمَّل", failed.length === 0);

console.log("\nفحوص محددة:");
let r = await say(".menu");
check("القائمة التلقائية", r.some((x) => x.includes("الأقسام")), ` → ${r[0]?.split("\n")[0]}`);
r = await say("/menu religion");
check("قائمة قسم", r.some((x) => x.includes("قسم religion")));

console.log("\nكل أمر مرة واحدة (الأول من كل إضافة):");
const rows = [];
for (const p of plugins) {
  const cmd = p.commands[0];
  const line = p.usePrefix ? `.${cmd}` : cmd;
  let replies;
  try { replies = await say(line, 900); } catch (e) { replies = [`!! ${e.message}`]; }
  const joined = replies.join(" | ");
  const err = /تعذر تنفيذ الأمر|غير مدعوم/.test(joined);
  const net = err && /fetch failed|ENOTFOUND|EAI_AGAIN|ECONN|timeout|aborted|HTTP \d+|network|abort/i.test(joined);
  const status = replies.length === 0 ? "صمت" : net ? "شبكة" : err ? "خطأ" : "رد";
  rows.push({ file: p.file, cmd, status, sample: joined.replace(/\s+/g, " ").slice(0, 70) });
}
const count = (s) => rows.filter((r) => r.status === s).length;
for (const r of rows.filter((r) => r.status === "خطأ" || r.status === "صمت")) console.log(`  [${r.status}] ${r.file} (${r.cmd}): ${r.sample}`);
console.log(`\nرد: ${count("رد")} | شبكة (لا إنترنت هنا): ${count("شبكة")} | صمت: ${count("صمت")} | خطأ: ${count("خطأ")}`);
fs.writeFileSync(path.join(dataDir, "report.json"), JSON.stringify(rows, null, 1));
console.log("تقرير:", path.join(dataDir, "report.json"));

check("لا أخطاء برمجية في الأوامر", count("خطأ") === 0);

console.log("\nلعبة (before hook):");
await say(".مسابقه", 600);
const ans = global.quiz.games.c1?.answer;
check("اللعبة بدأت", !!ans);
r = await say("كلام خاطئ", 500);
check("جواب خاطئ: صمت", r.length === 0);
r = await say(ans, 800);
check("جواب صحيح: نقطة", r.some((x) => x.includes("نقطه")), ` → ${r[0] ?? ""}`);

bot.stop(); flush(); server.close();
console.log(bad === 0 ? "\nنجح الاختبار" : `\nفشل ${bad} فحص`);
process.exit(bad === 0 ? 0 : 1);
