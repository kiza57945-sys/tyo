class_name BotTemplate
extends RefCounted
## يولّد ملف بوت جاهز (فيه المفتاح وشرح الخطوات) من رسالة BotFather

const LIB_URL := "https://raw.githubusercontent.com/kiza57945-sys/tyo/main/bots/majlis-bot.mjs"

## يستخرج {username, token} من نص رسالة BotFather، أو {} إن لم يكن فيها مفتاح
static func parse(body: String) -> Dictionary:
	var u := RegEx.create_from_string("@([a-z0-9_]{3,24})").search(body)
	if u == null:
		return {}
	var token := ""
	for line in body.split("\n"):
		var l := line.strip_edges()
		if l.length() >= 35 and RegEx.create_from_string("^[A-Za-z0-9_-]+$").search(l) != null:
			token = l
	if token == "":
		return {}
	return {"username": u.get_string(1), "token": token}

static func make(username: String, token: String) -> String:
	return """// ════════════════════════════════════════════════════════
//  بوت ZenoChat: @{u}
//  ملف جاهز للتشغيل. اقرأ الخطوات أدناه ثم شغّله.
// ════════════════════════════════════════════════════════
//
// ⚠️ تحذير: هذا الملف فيه المفتاح السري للبوت. لا تنشره ولا ترفعه على GitHub.
//    إذا تسرّب المفتاح أرسل /token @{u} لـ BotFather فيُبطل القديم.
//
// ── الخطوات ──────────────────────────────────────────────
// 1) ثبّت Node.js (الإصدار 18 أو أحدث) من https://nodejs.org
// 2) أنشئ مجلداً جديداً وضع فيه هذا الملف باسم  my_bot.mjs
// 3) حمّل مكتبة البوت بجانبه (أمر واحد):
//      curl -O {lib}
// 4) شغّل البوت:
//      node my_bot.mjs
//    سيطبع الكونسول «كود ربط» من 6 خانات.
// 5) في تطبيق ZenoChat: الشاشة الرئيسية ⋮ ← ربط بوت ← أدخل الكود،
//    فتفتح محادثة البوت. الكود صالح 10 دقائق (أعد التشغيل لكود جديد).
// 6) اترك الأمر يعمل. إذا أغلقت الكونسول يتوقف البوت.
//    لتشغيله دائماً على خادم: استخدم  pm2 start my_bot.mjs  أو خدمة استضافة.
//
// ── ملاحظات ──────────────────────────────────────────────
// • أوامر البوت تُنشر تلقائياً في قائمة التطبيق عند تشغيل البوت (من أوصاف bot.command أدناه).
//   ويمكنك أيضاً إدارتها يدوياً عبر BotFather: /addcommand @{u} start - ابدأ
// ════════════════════════════════════════════════════════

import { MajlisBot } from "./majlis-bot.mjs";

const bot = new MajlisBot({
  username: "{u}",
  token: "{t}", // المفتاح السري. لا تشاركه
});

// ── أوامر البوت (عدّلها كما تشاء) ──────────────────────────
// ctx.reply("نص")   يرد في نفس المحادثة
// ctx.args          الكلمات بعد الأمر (مصفوفة)
// ctx.rest          النص بعد الأمر كاملاً
// ctx.sender.name   اسم من كتب الأمر

// الوصف (المعامل الثالث) يظهر للمستخدمين في قائمة أوامر البوت داخل التطبيق،
// ويُنشر تلقائياً عند تشغيل البوت. لإضافة أمر: أضف سطر bot.command جديداً بوصفه ثم أعد التشغيل.
bot.command("start", (ctx) =>
  ctx.reply(`أهلاً ${ctx.sender.name ?? ""}! أنا بوت جديد على ZenoChat 🤖\\nاكتب /help لأعرض لك الأوامر.`), "البداية");

bot.command("help", (ctx) =>
  ctx.reply(["الأوامر:", "/start — البداية", "/help — المساعدة", "/ping — اختبار", "/echo نص — أكرر كلامك"].join("\\n")), "قائمة الأوامر");

bot.command("ping", (ctx) => ctx.reply("pong 🏓"), "اختبار الاتصال");

bot.command("echo", (ctx) => ctx.reply(ctx.rest || "اكتب نصاً بعد الأمر، مثل: /echo مرحبا"), "أكرر ما تكتبه");

// ردّ على أي رسالة عادية (ليست أمراً)
bot.onText((ctx) => {
  if (/^(مرحبا|السلام عليكم|hi|hello)/i.test(ctx.text.trim())) return ctx.reply("أهلاً وسهلاً! 👋");
});

bot.start().catch((e) => { console.error(e.message); process.exit(1); });
""".format({"u": username, "t": token, "lib": LIB_URL})
