# بوتات مجلس

## ما هو البوت؟
البوت **حساب في مجلس** له اسم مستخدم ينتهي بـ `_bot` ومفتاح سري. لا يرتبط برقم هاتف ولا يحتاج واتساب.
برنامج صغير (Node.js) تشغّله أنت على حاسوبك أو خادم يدخل بمفتاح البوت، ويقرأ رسائل المحادثات التي أُضيف إليها، ويرد عليها.

## الخطوات
1. **أنشئ البوت من التطبيق:** الملف الشخصي ← بوتاتي ← اكتب اسماً ← إنشاء. سيظهر **المفتاح مرة واحدة**، انسخه فوراً.
   (حدّ أقصى 5 بوتات لكل حساب. «مفتاح جديد» يولّد مفتاحاً آخر ويبطل القديم.)
2. **أضف البوت إلى محادثة:** ابحث عنه بالاسم في «محادثة جديدة» (تجده بعلامة «بوت»)، أو أضفه عند إنشاء مجموعة.
3. **شغّل البرنامج** (يلزم Node.js 18 أو أحدث، ولا توجد مكتبات للتثبيت):

       cd bots
       MAJLIS_USER=helper_bot MAJLIS_TOKEN=المفتاح_هنا node example-bot.mjs

   على ويندوز (PowerShell):

       $env:MAJLIS_USER="helper_bot"; $env:MAJLIS_TOKEN="المفتاح_هنا"; node example-bot.mjs

4. اكتب `/help` للبوت في المحادثة.

البوت يرد فقط ما دام البرنامج يعمل. ليبقى يعمل دائماً شغّله على خادم صغير أو Raspberry Pi أو خدمة استضافة (مثل `pm2` أو `systemd`).

## كتابة بوتك
انسخ `example-bot.mjs` وعدّل:

    import { MajlisBot } from "./majlis-bot.mjs";
    const bot = new MajlisBot({ username: process.env.MAJLIS_USER, token: process.env.MAJLIS_TOKEN });

    bot.command("salam", (ctx) => ctx.reply(`وعليكم السلام يا ${ctx.sender.name}`));
    bot.onText((ctx) => { if (ctx.text.includes("شكرا")) return ctx.reply("العفو!"); });
    bot.start();

ما في `ctx`: `text` و `command` و `args` و `rest` (النص بعد الأمر) و `sender` (`id` و `username` و `name` و `isBot`) و `conversationId` و `reply(نص)`.

## ملاحظات
- يتجاهل البوت رسائله ورسائل البوتات الأخرى تفادياً للحلقات (يمكن تغيير ذلك بـ `answerBots: true`).
- في المجموعات يمكن توجيه الأمر لبوت بعينه: `/ping@helper_bot`.
- لا يرد على الرسائل القديمة قبل تشغيله، فقط الجديدة.
- يجلب الرسائل كل ثانيتين (`pollMs`) ويعيد المحاولة تلقائياً عند انقطاع الإنترنت.
- اختبار ذاتي بخادم وهمي: `node test-bot.mjs`.
- **لا تضع المفتاح داخل الكود أو في مستودع عام.** استخدم متغيرات البيئة.

## الأزرار
```js
bot.command("menu", (ctx) => ctx.reply("اختر:", { buttons: [[{ text: "👍 نعم", data: "yes" }, { text: "👎 لا", data: "no" }]] }));
bot.onButton((ctx) => ctx.reply(`ضغط ${ctx.sender.name}: ${ctx.data}`));
```
حتى 8 صفوف و4 أزرار بالصف؛ النص ≤40 والبيانات ≤64.
