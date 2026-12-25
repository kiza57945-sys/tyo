// يجمّع الدالة السحابية في ملف واحد:  AIZEN_DIR=/مسار/Aizen_Bot node build.mjs [--test]
// الناتج: dist/index.ts  (يُنشر كدالة bot-runner). --test يترك axios/cheerio خارجياً لتجربتها في Node.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { build } from "esbuild";
import { DENY } from "../../bots/aizen-adapter/adapter.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const dir = path.resolve(process.env.AIZEN_DIR ?? "");
const test = process.argv.includes("--test");
if (!fs.existsSync(path.join(dir, "plugins"))) { console.error("AIZEN_DIR غير صحيح"); process.exit(1); }

// أقسام آمنة تعمل نصياً. كل ما عداها (تنزيل، ملصقات، تحرير صور، إدارة، حماية، owner...) غير مضمَّن.
const ALLOW_DIRS = new Set(["fun", "religion", "islamic", "game", "bank", "esclach", "info", "guild", "guilds", "ai", "search", "tools", "other"]);
// مكتبات/دوال تدل على اعتماد على وسائط أو نظام أو واتساب
const BAD_SRC = /lib\/aizen|sticker_sound|bot_protection|sharp|wa-sticker-formatter|baileys|child_process|archiver|ffmpeg|\beval\(|new Function|process\.exit|exec\(|spawn\(/;

const files = [];
(function walk(d) {
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const p = path.join(d, e.name);
    if (e.isDirectory()) walk(p); else if (e.name.endsWith(".js")) files.push(p);
  }
})(path.join(dir, "plugins"));

const picked = [];
const skipped = [];
for (const f of files.sort()) {
  const rel = path.relative(path.join(dir, "plugins"), f);
  const top = rel.split(path.sep)[0];
  const inDir = rel.includes(path.sep);
  if (DENY.some((r) => r.test(f))) { skipped.push([rel, "deny"]); continue; }
  if (inDir && !ALLOW_DIRS.has(top)) { skipped.push([rel, "قسم غير مسموح"]); continue; }
  const src = fs.readFileSync(f, "utf8");
  // مفاتيح API مكتوبة داخل الإضافة (تخص غيرك): لا تُضمَّن أبداً كي لا تتسرّب
  if (/AIza[0-9A-Za-z_\-]{30,}|sk-[A-Za-z0-9]{20,}|ghp_[A-Za-z0-9]{30,}|gsk_[A-Za-z0-9]{20,}/.test(src)) { skipped.push([rel, "فيها مفتاح API مكتوب"]); continue; }
  // أرقام هواتف/معرّفات جروبات حقيقية أو حمولات base64 طويلة (تسرّب خصوصية أو حمولات «كراش» لواتساب)
  if (/\b(20|21|96|97|98|212)\d{9,11}\b|\d{10,}@g\.us|[A-Za-z0-9+\/]{200,}|NIXL|CertificateChain/.test(src)) { skipped.push([rel, "أرقام/حمولات مشبوهة"]); continue; }
  if (BAD_SRC.test(src)) { skipped.push([rel, "يعتمد على وسائط/نظام"]); continue; }
  picked.push(f);
}

const gen = path.join(here, "plugins_gen.js");
fs.writeFileSync(gen,
  picked.map((f, i) => `import h${i} from ${JSON.stringify(f)};`).join("\n") +
  `\nexport default [\n${picked.map((f, i) => `  [${JSON.stringify(path.relative(dir, f))}, h${i}],`).join("\n")}\n];\n`);

const NODE = ["path", "os", "crypto", "util", "url", "stream", "buffer", "module", "events", "http", "https", "zlib", "querystring", "assert", "tty", "net", "tls", "string_decoder", "async_hooks"];
const plug = {
  name: "aizen",
  setup(b) {
    b.onResolve({ filter: /^aizen:db$/ }, () => ({ path: path.join(dir, "system/UltraDB.js") }));
    b.onResolve({ filter: /^aizen:plugins$/ }, () => ({ path: gen }));
    b.onResolve({ filter: /^(node:)?fs$/ }, () => ({ path: path.join(here, "shims/vfs.js") }));
    b.onResolve({ filter: /^(node:)?fs\/promises$/ }, () => ({ path: path.join(here, "shims/vfs.js") }));
    b.onResolve({ filter: /^(sharp|wa-sticker-formatter|@whiskeysockets\/baileys|archiver)$/ }, () => ({ path: path.join(here, "shims/stub.js") }));
    b.onResolve({ filter: /^(node:)?child_process$/ }, () => ({ path: path.join(here, "shims/child_process.js") }));
    b.onResolve({ filter: new RegExp(`^(${NODE.join("|")})$`) }, (a) => ({ path: "node:" + a.path, external: true }));
    b.onResolve({ filter: /^axios$/ }, () => ({ path: path.join(here, "shims/axios.js") }));
    b.onResolve({ filter: /^(cheerio|file-type|form-data|chokidar|pino)$/ }, () => ({ path: path.join(here, "shims/stub.js") }));
  },
};

fs.mkdirSync(path.join(here, "dist"), { recursive: true });
const out = path.join(test ? dir : here, test ? "zeno-bundle.mjs" : "bundle/aizen.mjs");
fs.mkdirSync(path.join(here, "bundle"), { recursive: true });
await build({
  entryPoints: [path.join(here, "aizen-glue.js")], bundle: true, format: "esm", platform: "node", outfile: out,
  plugins: [plug], external: ["node:*"],
  nodePaths: [path.join(dir, "node_modules")], logLevel: "error", legalComments: "none",
});
fs.rmSync(gen, { force: true });
console.log(`مضمَّنة: ${picked.length} | مستثناة: ${skipped.length} → ${out} (${(fs.statSync(out).size / 1024).toFixed(0)} KB)`);
if (process.argv.includes("--list")) for (const [r, w] of skipped) console.log("  تخطّي", r, "—", w);
