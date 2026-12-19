# ZenoChat (زينو شات)

تطبيق محادثات عربي لأندرويد (Godot 4.6 + Supabase).

**الميزات:** محادثات خاصة، مجموعات بمالك ومشرفين، قنوات عامة وخاصة (النشر للمشرفين)، إرسال الصور، ملصقات مدمجة،
صور شخصية، بوتات (`bots/`)، توثيق الحسابات، حساب مطوّر بلوحة تحكم، و**Zeno AI** (يجيب ويولّد صور وملصقات).

## الأوامر في أي محادثة
`@zeno سؤالك` · `/imagine وصف` · `/sticker وصف` — وفي محادثة Zeno المباشرة يرد على كل رسالة.

## البنية
- `scripts/` واجهة التطبيق (GDScript). `icons/` Lucide. `stickers/` ملصقات SVG.
- `supabase/functions/zeno/` دالة Zeno AI (Pollinations، بلا مفتاح). لرفع حدود الخدمة المجانية أضف سرّ `ZENO_API_KEY`.
- `bots/` إطار بوتات Node ومنقول أيزن (`bots/aizen`).
- الصلاحيات كلها في قاعدة البيانات (RLS + دوال)، والمطوّر هو من `profiles.role = 'developer'`.

## البناء
GitHub Actions (`.github/workflows/build-apk.yml`) يبني `zenochat` APK ويرفعه في Releases.
