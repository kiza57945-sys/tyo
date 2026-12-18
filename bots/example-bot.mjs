// بوت مثال. التشغيل:
//   MAJLIS_USER=helper_bot MAJLIS_TOKEN=المفتاح node example-bot.mjs
import { MajlisBot } from "./majlis-bot.mjs";

const bot = new MajlisBot({
  username: process.env.MAJLIS_USER,
  token: process.env.MAJLIS_TOKEN,
  url: process.env.MAJLIS_URL, // اختياري (للاختبار)
  pollMs: process.env.MAJLIS_POLL_MS ? Number(process.env.MAJLIS_POLL_MS) : undefined,
});

const help = [
  "الأوامر المتاحة:",
  "/ping — اختبار الاتصال",
  "/time — الوقت الآن",
  "/dice — رمي نرد",
  "/echo نص — أكرر ما تكتب",
  "/choose أ ب ج — أختار لك واحداً",
  "/مساعدة — هذه القائمة",
].join("\n");

bot.command("start", (ctx) => ctx.reply(`أهلاً ${ctx.sender.name ?? ""}! اكتب /help لأعرض لك الأوامر.`));
bot.command("help", (ctx) => ctx.reply(help));
bot.command("مساعدة", (ctx) => ctx.reply(help));
bot.command("ping", (ctx) => ctx.reply("pong"));
bot.command("time", (ctx) =>
  ctx.reply(new Date().toLocaleString("ar", { dateStyle: "full", timeStyle: "short" })));
bot.command("dice", (ctx) => ctx.reply(`🎲 ${1 + Math.floor(Math.random() * 6)}`));
bot.command("echo", (ctx) => ctx.reply(ctx.rest || "اكتب نصاً بعد الأمر، مثل: /echo مرحبا"));
bot.command("choose", (ctx) =>
  ctx.reply(ctx.args.length ? `اخترت لك: ${ctx.args[Math.floor(Math.random() * ctx.args.length)]}` : "اكتب خيارات، مثل: /choose شاي قهوة"));

// رد على التحية في أي محادثة يكون البوت عضواً فيها
bot.onText((ctx) => {
  if (/^(مرحبا|السلام عليكم|hi|hello)/i.test(ctx.text.trim())) return ctx.reply("أهلاً وسهلاً! اكتب /help لأعرض لك ما أستطيع فعله.");
});

bot.start().catch((e) => { console.error(e.message); process.exit(1); });
