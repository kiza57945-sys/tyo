// أيزن على مجلس — يعمل داخل Supabase. يُستدعى من قاعدة البيانات (trigger + pg_net) برأس x-zune-hook.
// يشغّل إضافات AIZEN (handler(m, {conn, text, ...})) ويحفظ حالته في جدول aizen_state.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { Buffer } from "node:buffer";

// deno-lint-ignore no-explicit-any
type A = any;
(globalThis as A).Buffer ??= Buffer;

const url = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const BOT = "aizen_bot";
const OWNERS = new Set(["miroir"]);
const PREFIXES = [".", "/", "!"];
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { "Content-Type": "application/json" } });

import * as nodeCrypto from "node:crypto";
import * as nodePath from "node:path";

// الإضافات تُقرأ وقت التشغيل من bundle.json في GitHub (ينتجه build_bundle.py) فيتحدّث البوت بمجرد push.
const BUNDLE_URL = "https://raw.githubusercontent.com/kiza57945-sys/tyo/main/supabase/functions/aizen/bundle.json";
let bundle: Record<string, string> | null = null;
let bundleAt = 0;
async function getBundle() {
  if (bundle && Date.now() - bundleAt < 600_000) return bundle;
  const r = await fetch(`${BUNDLE_URL}?t=${Math.floor(Date.now() / 300_000)}`, { signal: AbortSignal.timeout(25_000) });
  if (!r.ok) throw new Error(`bundle ${r.status}`);
  bundle = await r.json();
  bundleAt = Date.now();
  plugins = null;
  return bundle!;
}
// نظام ملفات وهمي في الذاكرة: بعض الإضافات تكتب ملفات مؤقتة قبل رفعها
const vfs = new Map<string, Uint8Array>();
const bytesOfData = (d: A) => (typeof d === "string" ? new TextEncoder().encode(d) : new Uint8Array(d));
const memfs: A = {
  existsSync: (p: A) => vfs.has(String(p)) || /(^|\/)tmp\/?$/.test(String(p)),
  mkdirSync() {}, readdirSync: () => [],
  writeFileSync: (p: A, d: A) => { vfs.set(String(p), bytesOfData(d)); },
  readFileSync: (p: A, enc?: A) => { const b = vfs.get(String(p)); if (!b) throw new Error(`ENOENT ${p}`); return enc ? new TextDecoder().decode(b) : Buffer.from(b); },
  unlinkSync: (p: A) => { vfs.delete(String(p)); }, rmSync: (p: A) => { vfs.delete(String(p)); },
  statSync: (p: A) => ({ size: vfs.get(String(p))?.length ?? 0, isFile: () => true }),
  createReadStream: (p: A) => ({ __buf: vfs.get(String(p)), __name: String(p).split("/").pop() }),
};
memfs.promises = { writeFile: async (p: A, d: A) => memfs.writeFileSync(p, d), readFile: async (p: A, e?: A) => memfs.readFileSync(p, e), unlink: async (p: A) => memfs.unlinkSync(p) };
const builtins: Record<string, A> = { "node:crypto": nodeCrypto, "node:path": nodePath, "node:fs": memfs };
const modCache = new Map<string, A>();
const __d = (m: A) => (m && m.default !== undefined ? m.default : m);
function __r(spec: string): A {
  if (builtins[spec]) return builtins[spec];
  if (modCache.has(spec)) return modCache.get(spec);
  const src = bundle?.[spec];
  if (src === undefined) throw new Error(`module not found: ${spec}`);
  const e: A = {};
  modCache.set(spec, e);
  new Function("__r", "__e", "__d", src)(__r, e, __d);
  return e;
}

type P = { file: string; handler: A; commands: string[]; category: string; usage: string[]; cooldown: number; usePrefix: boolean; ownerOnly: boolean; groupOnly: boolean };
let plugins: P[] | null = null;
async function loadPlugins(): Promise<P[]> {
  const b = await getBundle();
  if (plugins) return plugins;
  modCache.clear();
  const out: P[] = [];
  for (const file of Object.keys(b).filter((k) => k.startsWith("plugins/"))) {
    try {
      const h = __r(file).default;
      if (typeof h !== "function") continue;
      const commands = (Array.isArray(h.command) ? h.command : h.command ? [h.command] : []).map((c: A) => String(c).toLowerCase());
      if (!commands.length || h.disabled) continue;
      out.push({
        file, handler: h, commands, category: file.split("/")[1] ?? "other",
        usage: Array.isArray(h.usage) ? h.usage : h.usage ? [h.usage] : [],
        cooldown: Number(h.cooldown ?? 0), usePrefix: h.usePrefix !== false,
        ownerOnly: !!(h.owner || h.rowner), groupOnly: !!h.group,
      });
    } catch (e) { console.error("plugin load failed", file, String(e).slice(0, 120)); }
  }
  plugins = out.sort((x, y) => x.file.localeCompare(y.file));
  return plugins;
}

// ------------------------------------------------------------ الحالة
const G = globalThis as A;
async function loadState(): Promise<string> {
  const { data } = await admin.from("aizen_state").select("data").eq("id", 1).maybeSingle();
  const d = data?.data ?? {};
  G.db = d.db ?? {};
  G.db.users ??= {}; G.db.groups ??= {};
  const mem = d.mem ?? {};
  G.quiz = mem.quiz ?? { games: {}, scores: {} };
  G.break = mem.break ?? { games: {}, scores: {} };
  G._gs = mem._gs ?? {};
  G._reservedTitles = mem._reservedTitles ?? {};
  G.AIZEN = { name: "Aizen", channel: { name: "Aizen", jid: "" }, owners: [...OWNERS] };
  G._mainOwners = [...OWNERS];
  return snapshot();
}
const snapshot = () => JSON.stringify({ db: G.db, mem: { quiz: G.quiz, break: G.break, _gs: G._gs, _reservedTitles: G._reservedTitles } }, (_k, v) => (typeof v === "function" ? undefined : v));
async function saveState(before: string) {
  const now = snapshot();
  if (now !== before) await admin.from("aizen_state").upsert({ id: 1, data: JSON.parse(now) });
}

// ------------------------------------------------------------ مساعدات
const cleanText = (t: unknown) => String(t ?? "").replace(/```/g, "").replace(/\*([^*\n]+)\*/g, "$1").replace(/^> ?/gm, "").trim();

let botId = "";
async function sendText(conv: string, text: string) {
  const t = cleanText(text);
  if (!t) return;
  for (let i = 0; i < t.length; i += 3800) {
    await admin.from("messages").insert({ conversation_id: conv, sender_id: botId, body: t.slice(i, i + 3800), kind: "text" });
  }
}
const EXT: Record<string, string> = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp", "image/gif": "gif", "audio/mpeg": "mp3", "audio/mp4": "m4a", "audio/ogg": "ogg", "video/mp4": "mp4", "application/pdf": "pdf" };
let seq = 0;
async function bytesOf(x: A): Promise<{ bytes: Uint8Array; type: string } | null> {
  if (!x) return null;
  if (x.url) {
    const r = await fetch(String(x.url), { signal: AbortSignal.timeout(40_000), headers: { "User-Agent": "Mozilla/5.0" } });
    if (!r.ok) return null;
    const bytes = new Uint8Array(await r.arrayBuffer());
    if (bytes.byteLength > 24_000_000) return null;
    return { bytes, type: (r.headers.get("content-type") ?? "application/octet-stream").split(";")[0] };
  }
  if (x instanceof Uint8Array) return { bytes: x, type: "application/octet-stream" };
  return null;
}
function sniff(b: Uint8Array, fallback: string) {
  if (b[0] === 0x89 && b[1] === 0x50) return "image/png";
  if (b[0] === 0xff && b[1] === 0xd8) return "image/jpeg";
  if (b[0] === 0x47 && b[1] === 0x49) return "image/gif";
  if (b[0] === 0x52 && b[1] === 0x49 && b[8] === 0x57) return "image/webp";
  if (b[0] === 0x49 && b[1] === 0x44) return "audio/mpeg";
  if (b[0] === 0xff && (b[1] & 0xe0) === 0xe0) return "audio/mpeg";
  return fallback;
}
async function sendMedia(conv: string, kind: "image" | "sticker" | "audio" | "file", src: A, caption: string, fname?: string) {
  const got = await bytesOf(src);
  if (!got) { if (src?.url) await sendText(conv, `${caption ? caption + "\n" : ""}${src.url}`); return; }
  const type = sniff(got.bytes, got.type);
  const real = kind === "image" && !type.startsWith("image/") ? "file" : kind;
  const path = `${conv}/aizen-${Date.now()}-${seq++}.${EXT[type] ?? "bin"}`;
  const up = await admin.storage.from("chat-media").upload(path, got.bytes, { contentType: type });
  if (up.error) { await sendText(conv, `${caption}\n${src?.url ?? ""}`); return; }
  const body = real === "audio" ? String(Math.max(2, Math.round(got.bytes.byteLength / 16000))) : real === "file" ? (fname ?? caption ?? "ملف") : cleanText(caption).slice(0, 1000);
  await admin.from("messages").insert({ conversation_id: conv, sender_id: botId, body, kind: real, media_path: path });
}

function makeConn(conv: string) {
  const base: A = {
    user: { id: `${BOT}@majlis`, name: BOT },
    async sendMessage(_chat: string, c: A = {}) {
      if (c.image) await sendMedia(conv, "image", c.image, c.caption ?? "");
      else if (c.sticker) await sendMedia(conv, "sticker", c.sticker, "");
      else if (c.audio) await sendMedia(conv, "audio", c.audio, "");
      else if (c.video) await sendMedia(conv, "file", c.video, c.caption ?? "فيديو", "فيديو.mp4");
      else if (c.document) await sendMedia(conv, "file", c.document, c.caption ?? c.fileName ?? "ملف", c.fileName);
      else { const t = c.text ?? c.caption ?? c.contentText; if (t != null) await sendText(conv, String(t)); }
      return { key: { id: "sent" } };
    },
    async msgUrl(_c: string, t: string) { await sendText(conv, t); return { key: { id: "sent" } }; },
    async getName(j: string) { return String(j).split("@")[0]; },
    async sendPresenceUpdate() {}, async readMessages() {},
  };
  return new Proxy(base, { get(t, k) { if (k in t) return t[k]; if (typeof k === "symbol" || k === "then") return undefined; return async () => { throw new Error(`conn.${String(k)} غير مدعوم في مجلس`); }; } });
}

// Api (emam-api) كما في البوت الأصلي
const MAP: A = {
  download: { instagram: { path: "/home/sections/Download/api/download/v1/instagram/snapinsta", params: ["url"] } },
  search: { pinterestImages: { path: "/home/sections/Search/api/api/pinterest/image", params: ["q"] } },
  tools: { editImage: { path: "/home/sections/Tools/api/api/process-image", params: ["imageUrl", "prompt"] }, checkResult: { path: "/home/sections/Tools/api/api/check-result", params: ["rid"] } },
};
const Api: A = Object.fromEntries(Object.entries(MAP).map(([cat, eps]: A) => [cat, Object.fromEntries(Object.entries(eps).map(([name, ep]: A) => [name, async (p: A = {}) => {
  for (const k of ep.params) if (!p[k]) throw new Error(`Missing: ${k}`);
  const u = new URL("https://emam-api.web.id" + ep.path);
  for (const [k, v] of Object.entries(p)) u.searchParams.set(k, String(v));
  const r = await fetch(u, { signal: AbortSignal.timeout(60_000) });
  return await r.json();
}]))]));

const MIMES: Record<string, string> = { jpg: "image/jpeg", jpeg: "image/jpeg", png: "image/png", webp: "image/webp", gif: "image/gif", mp3: "audio/mpeg", m4a: "audio/mp4", ogg: "audio/ogg", mp4: "video/mp4", wav: "audio/wav", pdf: "application/pdf" };
function mediaObj(row: A): A | null {
  if (!row?.media_path) return null;
  const ext = String(row.media_path).split(".").pop()!.toLowerCase();
  const mimetype = MIMES[ext] ?? "application/octet-stream";
  const o: A = {
    id: row.id, mimetype, mime: mimetype, text: row.body ?? "", mtype: mimetype.startsWith("image") ? "imageMessage" : mimetype.startsWith("audio") ? "audioMessage" : mimetype.startsWith("video") ? "videoMessage" : "documentMessage",
    download: async () => { const { data, error } = await admin.storage.from("chat-media").download(row.media_path); if (error || !data) throw new Error("تعذر تنزيل الوسائط"); return Buffer.from(new Uint8Array(await data.arrayBuffer())); },
  };
  o.msg = o;
  return o;
}

const lastUse = new Map<string, number>();

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  const { data: sec } = await admin.from("zune_secret").select("v").eq("k", "hook").maybeSingle();
  if (!sec || req.headers.get("x-zune-hook") !== sec.v) return json({ error: "unauthorized" }, 401);
  const body = await req.json().catch(() => ({}));
  const { data: msg } = await admin.from("messages").select("id,conversation_id,sender_id,body,kind,media_path,reply_to").eq("id", body.message_id).maybeSingle();
  if (!msg || !["text", "image"].includes(msg.kind) || !msg.body) return json({ ok: true });
  const { data: me } = await admin.from("profiles").select("id").eq("username", BOT).maybeSingle();
  if (!me || me.id === msg.sender_id) return json({ ok: true });
  botId = me.id;
  const { data: sender } = await admin.from("profiles").select("id,username,display_name,is_bot").eq("id", msg.sender_id).maybeSingle();
  if (!sender || sender.is_bot) return json({ ok: true });
  const { data: conv } = await admin.from("conversations").select("id,is_group").eq("id", msg.conversation_id).maybeSingle();
  if (!conv) return json({ ok: true });

  const before = await loadState();
  const list = await loadPlugins();
  const byCommand = new Map<string, P>();
  const noPrefix = new Map<string, P>();
  for (const p of list) for (const c of p.commands) { byCommand.set(c, p); if (!p.usePrefix) noPrefix.set(c, p); }

  const text = String(msg.body).trim();
  const uname = String(sender.username).toLowerCase();
  const isOwner = OWNERS.has(uname);
  const usedPrefix = PREFIXES.find((p) => text.startsWith(p)) ?? "";
  const afterPrefix = usedPrefix ? text.slice(usedPrefix.length).trim() : text;
  const [first = "", ...restArr] = afterPrefix.split(/\s+/);
  const command = first.toLowerCase();
  const rest = restArr.join(" ");

  const names = [...text.matchAll(/@([a-zA-Z0-9_]{3,20})/g)].map((x) => x[1].toLowerCase()).filter((n) => n !== uname);
  const mentioned: string[] = [];
  if (names.length) {
    const { data: us } = await admin.from("profiles").select("username").in("username", names);
    for (const u of us ?? []) mentioned.push(`${u.username}@majlis`);
  }
  const senderJid = `${uname}@majlis`;
  const m: A = {
    id: msg.id, chat: conv.id, sender: senderJid, from: senderJid, pushName: sender.display_name ?? uname, name: sender.display_name ?? uname,
    text: usedPrefix || noPrefix.has(command) ? rest : text, body: text, prefix: usedPrefix, isGroup: !!conv.is_group, isOwner, isAdmin: isOwner, isBotAdmin: true, fromMe: false,
    mentionedJid: mentioned, quoted: null as A, key: { id: String(msg.id), remoteJid: conv.id, fromMe: false, participant: senderJid }, message: { conversation: text },
    reply: async (t: string) => { await sendText(conv.id, t); return { key: { id: "sent" } }; }, react: async () => {},
  };
  if (msg.reply_to) {
    const { data: qr } = await admin.from("messages").select("id,body,kind,media_path").eq("id", msg.reply_to).maybeSingle();
    if (qr) { m.quoted = mediaObj(qr) ?? { id: qr.id, text: qr.body ?? "", mimetype: "", msg: { mimetype: "" }, download: async () => { throw new Error("لا توجد وسائط"); } }; m.quoted.sender = senderJid; }
  }
  const own = msg.kind === "image" ? mediaObj(msg) : null;
  if (own) Object.assign(m, { mimetype: own.mimetype, mime: own.mimetype, mtype: own.mtype, msg: own, download: own.download });
  const conn = makeConn(conv.id);
  const ctxBase = { conn, Api, bot: { config: { owners: [...OWNERS] }, username: BOT }, config: { owners: [...OWNERS] }, isOwner, isAdmin: isOwner, isBotAdmin: true };

  const work = (async () => {
    // اختيار رقم قسم من القائمة (خلال دقيقتين من فتحها)
    const mp = G.db.menus?.[conv.id];
    if (mp && Date.now() - mp < 120_000 && /^\d{1,2}$/.test(text) && msg.kind === "text") {
      const n = Number(text);
      if (n >= 1 && n <= CATS.length) { delete G.db.menus[conv.id]; return await showCat(list, n, conv.id); }
      return await sendText(conv.id, "❌≥ اختار رقم من القائمة بس");
    }
    // خطافات before (إجابات الألعاب…)
    for (const p of list) {
      if (typeof p.handler.before !== "function") continue;
      try { await p.handler.before({ ...m, text }, ctxBase); } catch (e) { console.error("before", p.file, String(e).slice(0, 100)); }
    }
    let p = (usedPrefix ? byCommand.get(command) : noPrefix.get(command));
    if (usedPrefix && p && !p.usePrefix && !PREFIXES.includes(usedPrefix)) p = undefined;
    if (!p) {
      if (usedPrefix && ["menu", "اوامر", "أوامر", "الاوامر", "القائمة", "قائمة", "help", "مساعدة"].includes(command)) { (G.db.menus ??= {})[conv.id] = Date.now(); return await menu(conv.id); }
      return;
    }
    if (p.ownerOnly && !isOwner) return await sendText(conv.id, "هذا الأمر للمالك فقط.");
    if (p.groupOnly && !conv.is_group) return await sendText(conv.id, "هذا الأمر يعمل في المجموعات فقط.");
    if (p.cooldown > 0) {
      const k = `${uname}:${command}`;
      if (Date.now() - (lastUse.get(k) ?? 0) < p.cooldown) return;
      lastUse.set(k, Date.now());
    }
    try {
      await p.handler(m, { ...ctxBase, text: rest, args: rest ? rest.split(/\s+/) : [], command, usedPrefix });
    } catch (e) {
      console.error("cmd", command, p.file, String(e).slice(0, 160));
      await sendText(conv.id, `تعذر تنفيذ الأمر: ${String((e as Error).message ?? e).slice(0, 120)}`);
    }
  })();
  await Promise.race([work, new Promise((r) => setTimeout(r, 110_000))]);
  await saveState(before);
  return json({ ok: true });
});

// القائمة بنفس تنسيق menu.js الأصلي: أقسام مرقّمة ثم الرد برقم القسم
const CATS: [number, string, string[], string][] = [
  [1, "التـحـمـيـل", ["download"], "🎐"], [2, "الـمـجـمـوعـات", ["group"], "🎋"], [3, "الـمـلـصـقـات", ["sticker"], "🔮"],
  [4, "الـمـطـوريـن", ["root"], "🎭"], [5, "امـثـلـه", ["example"], "🧸"], [6, "الـادوات", ["tools"], "🧧"],
  [7, "الـبـحـث", ["search"], "🌐"], [8, "الادمــن", ["admin"], "🌿"], [9, "الالــعـاب", ["game", "esclach", "fun"], "🎮"],
  [10, "الچيف", ["gif"], "🗽"], [11, "الـبــنـك", ["bank"], "🏦"], [12, "الـذكـاء الاصـطـنـاعـي", ["ai"], "🤖"],
  [13, "الـبـوتـات الـفـرعـي", ["sub"], "📎"], [14, "مـعـلومـات الـبـوت", ["info"], "🗃️"], [15, "الـالــقــاب", ["guild", "guilds"], "✏️"],
  [16, "الـلـوجـوهــات", ["editor"], "📿"], [17, "تـغـيـر الاصـوات", ["voices"], "📢"], [18, "أخــرى", ["other", "religion", "islamic"], "🎲"],
];
async function menu(conv: string) {
  const txt = `رَبَّنَا اغْفِرْ لَنَا وَلِإِخْوَانِنَا الَّذِينَ سَبَقُونَا بِالْإِيمَانِ
وَلَا تَجْعَلْ فِي قُلُوبِنَا غِلًّا لِّلَّذِينَ آمَنُوا رَبَّنَا إِنَّكَ رَءُوفٌ رَّحِيمٌ
╭─┈─┈─┈─⟞🎲⟝─┈─┈─┈─╮
${CATS.map((c) => `┃ ⌯︙${c[0]} ~ قـسـم ${c[1]} ${c[3]}`).join("\n")}
╰─┈─┈─┈─⟞🎲⟝─┈─┈─┈─╯
رد بـ رقـم الـقـسـم فـقـط بـدون نـقـطـه`;
  await admin.from("messages").insert({ conversation_id: conv, sender_id: botId, body: txt, kind: "text" });
}
async function showCat(list: P[], n: number, conv: string) {
  const c = CATS[n - 1];
  const cmds = list.filter((p) => c[2].includes(p.category));
  if (!cmds.length) return await sendText(conv, "❌≥ القسم فاضي");
  const lines = [...new Set(cmds.flatMap((p) => (p.usage.length ? p.usage : [p.commands[0]]).map((u) => `┃${c[3]} /${u}`)))];
  const txt = `╭─┈─┈─┈─⟞${c[3]}⟝─┈─┈─┈─╮
┃ ⌯︙ قـسـم ${c[1]} ${c[3]}
╰─┈─┈─┈─⟞${c[3]}⟝─┈─┈─┈─╯

${lines.join("\n")}

╭─┈─┈─┈─⟞${c[3]}⟝─┈─┈─┈─╮
┃ ⌯︙ AIZEN BOT
╰─┈─┈─┈─⟞${c[3]}⟝─┈─┈─┈─╯`;
  await admin.from("messages").insert({ conversation_id: conv, sender_id: botId, body: txt, kind: "text" });
}
