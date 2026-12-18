// تشغيل بوت أيزن على مجلس:
//   MAJLIS_USER=aizen MAJLIS_TOKEN=... AIZEN_OWNERS=اسمك node main.mjs
import path from "node:path";
import { fileURLToPath } from "node:url";
import { MajlisBot } from "../majlis-bot.mjs";
import { createDB } from "./runtime/db.mjs";
import { loadPlugins, attach } from "./runtime/compat.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const env = process.env;

export async function start(o = {}) {
  const log = o.log ?? console.log;
  const dataDir = o.dataDir ?? env.AIZEN_DATA_DIR ?? path.join(here, "data");
  const owners = new Set((o.owners ?? env.AIZEN_OWNERS ?? "").toString().split(",").map((s) => s.trim().toLowerCase()).filter(Boolean));

  // الحالة العامة التي تتوقعها الإضافات الأصلية
  const { db, flush } = createDB(path.join(dataDir, "database.json"));
  global.db = db;
  global._gs ??= {};
  global.quiz ??= { games: {}, scores: {} };
  global.break ??= { games: {}, scores: {} };
  global.AIZEN ??= { name: "Aizen", channel: { name: "Aizen", jid: "" }, owners: [...owners] };

  const { plugins, failed } = await loadPlugins(path.join(here, "plugins"));
  for (const f of failed) log(`تعذر تحميل ${f.file}: ${f.error}`);

  const bot = new MajlisBot({
    username: o.username ?? env.MAJLIS_USER, token: o.token ?? env.MAJLIS_TOKEN,
    url: o.url ?? env.MAJLIS_URL, key: o.key ?? env.MAJLIS_KEY,
    pollMs: o.pollMs ?? (env.MAJLIS_POLL_MS ? Number(env.MAJLIS_POLL_MS) : undefined),
    prefixes: o.prefixes ?? [".", "/", "!"], log,
  });
  const info = attach(bot, { plugins, owners, log });
  log(`أيزن: ${info.commands} أمراً في ${info.categories} أقسام (${failed.length} إضافة لم تُحمَّل)`);
  process.once("SIGINT", () => { flush(); bot.stop(); process.exit(0); });
  const done = bot.start(); // حلقة لا تنتهي حتى stop()
  await new Promise((r) => setTimeout(r, 0));
  const ready = new Promise((res, rej) => { done.catch(rej); const t = setInterval(() => { if (bot.running) { clearInterval(t); res(); } }, 20); });
  await ready;
  return { bot, plugins, failed, flush, done };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  if (!env.MAJLIS_USER || !env.MAJLIS_TOKEN) { console.error("حدد MAJLIS_USER وMAJLIS_TOKEN"); process.exit(1); }
  start().catch((e) => { console.error(e.message); process.exit(1); });
}
