// وصلة ايزن ⇄ ZenoChat
// تشغّل إضافات بوت ايزن (plugins/*.js) الأصلية داخل ZenoChat بلا تعديل تقريباً.
// الاستعمال:  AIZEN_DIR=/المسار/Aizen_Bot ZENO_BOT=my_bot ZENO_TOKEN=المفتاح node adapter.mjs
// (يلزم تنفيذ npm install داخل مجلد ايزن مرة واحدة)
import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";
import { AsyncLocalStorage } from "node:async_hooks";
import { pathToFileURL } from "node:url";

// ------------------------------------------------------------ إعدادات
// إضافات خطرة أو خاصة بواتساب فقط: لا تُحمَّل أبداً (تنفيذ أوامر على الجهاز، تعديل الملفات،
// جلسات واتساب فرعية، تحكم بالإضافات...). القائمة تُطابق مسار الملف.
export const DENY = [
  /owner[\\/](exec|cleanall|clean|storage|control_plugins)\.js$/i,
  /منصة\.js$/, /سكربتي\.js$/,
  /[\\/]subs?[\\/]/, /[\\/]sub\.js$/,
  /[\\/]example[\\/]/,
];
const MAX_TEXT = 3900;

const als = new AsyncLocalStorage();
const log = (...a) => console.log(`[AIZEN⇄ZENO ${new Date().toISOString().slice(11, 19)}]`, ...a);

class Unsupported extends Error {}

// ------------------------------------------------------------ معرفات رقمية
// إضافات ايزن تتوقع JID برقم (يُنزع منه كل ما ليس رقماً)، فنحوّل مستخدمي ZenoChat إلى رقم ثابت.
export class Ids {
  constructor() { this.toUuid = new Map(); this.toNum = new Map(); }
  num(uuid) {
    if (this.toNum.has(uuid)) return this.toNum.get(uuid);
    const h = crypto.createHash("sha1").update(uuid).digest();
    let n = 100000000000n + (BigInt("0x" + h.subarray(0, 6).toString("hex")) % 800000000000n);
    while (this.toUuid.has(String(n)) && this.toUuid.get(String(n)) !== uuid) n++;
    const s = String(n);
    this.toNum.set(uuid, s); this.toUuid.set(s, uuid);
    return s;
  }
  jid(uuid) { return `${this.num(uuid)}@s.whatsapp.net`; }
  uuidOf(jid) { return this.toUuid.get(String(jid || "").split("@")[0].split(":")[0].replace(/\D/g, "")); }
}

// ------------------------------------------------------------ تحويل المحتوى إلى نص
function mentionsToText(text, mentions, ids, nameOf) {
  let t = String(text ?? "");
  for (const j of mentions ?? []) {
    const n = String(j).split("@")[0];
    const u = ids.uuidOf(j);
    const nm = (u && nameOf(u)) || n;
    t = t.split("@" + n).join("@" + nm);
  }
  return t;
}

function contentToText(c, ids, nameOf) {
  if (typeof c === "string") return c;
  if (!c || typeof c !== "object") return "";
  const parts = [];
  const cap = c.text ?? c.caption ?? c.contentText ?? "";
  if (cap) parts.push(mentionsToText(cap, c.mentions ?? c.contextInfo?.mentionedJid, ids, nameOf));
  for (const k of ["image", "video", "audio", "document", "sticker"]) {
    if (!c[k]) continue;
    const u = typeof c[k] === "object" && !Buffer.isBuffer(c[k]) ? (c[k].url ?? "") : "";
    if (typeof u === "string" && /^https?:/.test(u)) parts.push(u);
    else if (!cap) parts.push(`📎 (${{ image: "صورة", video: "فيديو", audio: "صوت", document: "ملف", sticker: "ملصق" }[k]} — غير مدعوم بعد في ZenoChat)`);
  }
  const btns = c.buttons ?? c.templateButtons ?? [];
  if (btns.length) {
    const lbl = btns.map((b) => b.buttonText?.displayText ?? b.quickReplyButton?.displayText ?? b.displayText ?? b.text ?? "").filter(Boolean);
    if (lbl.length) parts.push(lbl.map((x) => `• ${x}`).join("\n"));
  }
  if (c.sections) {
    for (const s of c.sections) {
      if (s.title) parts.push(`— ${s.title} —`);
      for (const r of s.rows ?? []) parts.push(`• ${r.title}${r.description ? ` — ${r.description}` : ""}`);
    }
  }
  if (c.footer) parts.push(c.footer);
  return parts.filter(Boolean).join("\n");
}

// ------------------------------------------------------------ الوصلة
export class AizenAdapter {
  /**
   * @param {object} o
   * @param {object} o.bot      كائن يشبه MajlisBot: send, api, resolveUsernames, me, username, onText, start
   * @param {string} o.dir      مجلد بوت ايزن
   * @param {string[]} [o.owners] أسماء مستخدمين (ZenoChat) يُعاملون كمطورين
   */
  constructor(o) {
    this.bot = o.bot;
    this.dir = path.resolve(o.dir);
    this.ownerNames = ["miroir", ...(o.owners ?? [])].map((x) => x.toLowerCase().replace(/^@/, ""));
    this.ids = new Ids();
    this.names = new Map(); // uuid -> display_name
    this.unames = new Map(); // uuid -> username
    this.plugins = [];
    this.skipped = [];
    this.groupCache = new Map();
    this.convOfJid = new Map(); // jid محادثة -> conversation id
    this.conn = this.#makeConn();
  }

  nameOf(uuid) { return this.unames.get(uuid) ? this.unames.get(uuid) : this.names.get(uuid); }

  /** تسجيل إضافة محمّلة مسبقاً (للتجميع داخل دالة سحابية) */
  addPlugin(file, h) {
    if (typeof h === "function" && h.command && !h.disabled) this.plugins.push({ file, h });
  }

  // ------- تحميل الإضافات
  async loadPlugins() {
    const root = path.join(this.dir, "plugins");
    const files = [];
    (function walk(d) {
      for (const e of fs.readdirSync(d, { withFileTypes: true })) {
        const p = path.join(d, e.name);
        if (e.isDirectory()) walk(p); else if (e.name.endsWith(".js")) files.push(p);
      }
    })(root);
    files.sort((a, b) => (/menu2\.js$/.test(b) ? 1 : 0) - (/menu2\.js$/.test(a) ? 1 : 0) || (a < b ? -1 : 1));
    for (const f of files) {
      const rel = path.relative(this.dir, f);
      if (DENY.some((r) => r.test(f))) { this.skipped.push([rel, "مستثناة لأسباب أمنية"]); continue; }
      try {
        const mod = await import(pathToFileURL(f).href + "?v=" + Date.now());
        const h = mod.default;
        if (typeof h !== "function" || !h.command) { this.skipped.push([rel, "ليست أمراً"]); continue; }
        if (h.disabled) { this.skipped.push([rel, "معطّلة"]); continue; }
        this.plugins.push({ file: rel, h });
      } catch (e) {
        this.skipped.push([rel, "فشل التحميل: " + String(e.message).split("\n")[0].slice(0, 90)]);
      }
    }
    return { loaded: this.plugins.length, skipped: this.skipped.length };
  }

  #matches(h, cmd) {
    const c = h.command;
    if (c instanceof RegExp) { c.lastIndex = 0; return c.test(cmd); }
    if (Array.isArray(c)) return c.some((x) => (x instanceof RegExp ? x.test(cmd) : String(x).toLowerCase() === cmd));
    return typeof c === "string" && c.toLowerCase() === cmd;
  }

  // ------- معلومات المجموعة
  async groupInfo(convId) {
    const hit = this.groupCache.get(convId);
    if (hit && Date.now() - hit.t < 60000) return hit.v;
    let v = { id: convId + "@g.us", subject: "", owner: "", participants: [] };
    try {
      const c = await this.bot.conversation(convId);
      v.subject = c?.name ?? "";
      const r = await this.bot.api(`/rest/v1/conversation_members?conversation_id=eq.${convId}&select=user_id,role,profiles(username,display_name)&limit=500`);
      for (const m of r.data ?? []) {
        this.names.set(m.user_id, m.profiles?.display_name ?? "");
        this.unames.set(m.user_id, m.profiles?.username ?? "");
        const admin = m.role === "owner" ? "superadmin" : m.role === "admin" ? "admin" : null;
        if (m.role === "owner") v.owner = this.ids.jid(m.user_id);
        v.participants.push({ id: this.ids.jid(m.user_id), admin });
      }
    } catch { /* نكتفي بما لدينا */ }
    this.groupCache.set(convId, { t: Date.now(), v });
    return v;
  }

  // ------- كائن conn
  #makeConn() {
    const self = this;
    const target = (jid) => {
      const cur = als.getStore()?.convId;
      return self.convOfJid.get(String(jid)) ?? cur;
    };
    const base = {
      user: { id: "0:0@s.whatsapp.net", jid: "0@s.whatsapp.net", name: "AIZEN" },
      contacts: {}, store: {},
      async sendMessage(jid, content) {
        const convId = target(jid);
        if (!convId) throw new Unsupported("no conversation");
        if (self.bot.sendMedia && content && typeof content === "object" && (content.sticker || content.image)) {
          const kind = content.sticker ? "sticker" : "image";
          const src = content.sticker ?? content.image;
          let bytes = Buffer.isBuffer(src) ? src
            : src?.url && /^https?:/.test(src.url) ? Buffer.from(await (await fetch(src.url)).arrayBuffer())
            : src?.url && fs.existsSync(src.url) ? fs.readFileSync(src.url) : null;
          if (bytes) {
            let mime = "image/jpeg";
            try { // نحوّل WebP/غيره إلى PNG (للملصقات) أو نتركه كما هو
              const sharp = (await import(pathToFileURL(path.join(self.dir, "node_modules/sharp/lib/index.js")).href)).default;
              if (kind === "sticker") { bytes = await sharp(bytes).png().toBuffer(); mime = "image/png"; }
              else { const meta = await sharp(bytes).metadata(); if (meta.format === "webp" || meta.format === "gif") { bytes = await sharp(bytes).png().toBuffer(); mime = "image/png"; } else mime = meta.format === "png" ? "image/png" : "image/jpeg"; }
            } catch { mime = kind === "sticker" ? "image/png" : "image/jpeg"; }
            await self.bot.sendMedia(convId, bytes, { kind, mime, caption: kind === "image" ? (content.caption ?? "") : "" });
            return;
          }
        }
        const t = contentToText(content, self.ids, (u) => self.nameOf(u));
        if (!t.trim()) return;
        await self.bot.send(convId, t.length > MAX_TEXT ? t.slice(0, MAX_TEXT) : t);
      },
      async reply(jid, text) { return base.sendMessage(jid, typeof text === "string" ? { text } : text); },
      async sendButton(jid, ...a) { return base.sendMessage(jid, { text: a.find((x) => typeof x === "string") ?? "" }); },
      async sendButtonNormal(jid, ...a) { return base.sendButton(jid, ...a); },
      async sendList(jid, ...a) { return base.sendButton(jid, ...a); },
      async groupMetadata(jid) {
        const id = target(jid);
        return id ? await self.groupInfo(id) : { id: String(jid), subject: "", participants: [] };
      },
      async getName(jid) { const u = self.ids.uuidOf(jid); return (u && self.names.get(u)) || String(jid).split("@")[0]; },
      async profilePictureUrl(jid) {
        const u = self.ids.uuidOf(jid);
        if (!u) throw new Unsupported("profilePictureUrl");
        const r = await self.bot.api(`/rest/v1/profiles?id=eq.${u}&select=avatar_url`);
        const url = r.data?.[0]?.avatar_url;
        if (!url) throw new Error("no profile picture");
        return url;
      },
      // إدارة الأعضاء عبر دوال ZenoChat (تنجح فقط إن كان البوت مشرفاً/مالكاً للمجموعة)
      async groupParticipantsUpdate(jid, users, action) {
        const conv = target(jid);
        if (!conv) throw new Unsupported("groupParticipantsUpdate");
        const out = [];
        for (const j of users) {
          const u = self.ids.uuidOf(j);
          if (!u) { out.push({ status: "404", jid: j }); continue; }
          let rpc, body;
          if (action === "remove") { rpc = "remove_member"; body = { conv, target: u }; }
          else if (action === "add") { rpc = "add_members"; body = { conv, ids: [u] }; }
          else if (action === "promote" || action === "demote") { rpc = "set_member_role"; body = { conv, target: u, new_role: action === "promote" ? "admin" : "member" }; }
          else throw new Unsupported("groupParticipantsUpdate:" + action);
          const r = await self.bot.api(`/rest/v1/rpc/${rpc}`, { method: "POST", body });
          out.push({ status: r.ok ? "200" : "403", jid: j });
        }
        self.groupCache.delete(conv);
        return out;
      },
      async presenceSubscribe() {}, async sendPresenceUpdate() {}, async readMessages() {},
    };
    return new Proxy(base, {
      get(t, k) {
        if (k in t) return t[k];
        if (typeof k === "symbol" || k === "then") return undefined;
        return async () => { throw new Unsupported(String(k)); };
      },
    });
  }

  // ------- بناء كائن الرسالة m
  async #buildM(ctx) {
    const msg = ctx.message;
    const convId = ctx.conversationId;
    const conv = await this.bot.conversation(convId);
    const isGroup = !!conv?.is_group;
    const senderId = msg.sender_id;
    this.names.set(senderId, ctx.sender.name ?? "");
    this.unames.set(senderId, ctx.sender.username ?? "");
    const sender = this.ids.jid(senderId);
    const chat = convId + (isGroup ? "@g.us" : "@s.whatsapp.net");
    this.convOfJid.set(chat, convId);
    this.convOfJid.set(sender, convId); // ردّ على المرسل في نفس المحادثة
    const text = String(msg.body ?? "");

    // إشارات @username
    const mentionedJid = [];
    const un = [...text.matchAll(/@([a-zA-Z0-9_]{3,20})/g)].map((x) => x[1]);
    if (un.length) {
      for (const u of await this.bot.resolveUsernames(un)) {
        this.names.set(u.id, u.display_name); this.unames.set(u.id, u.username);
        mentionedJid.push(this.ids.jid(u.id));
      }
    }

    let quoted = null;
    if (msg.reply_to) {
      try {
        const r = await this.bot.api(`/rest/v1/messages?id=eq.${msg.reply_to}&select=id,sender_id,body,kind,media_path,profiles(username,display_name)`);
        const q = r.data?.[0];
        if (q) {
          this.names.set(q.sender_id, q.profiles?.display_name ?? ""); this.unames.set(q.sender_id, q.profiles?.username ?? "");
          const qs = this.ids.jid(q.sender_id);
          this.convOfJid.set(qs, convId);
          const isImg = q.kind === "image" || q.kind === "sticker";
          const mime = q.kind === "sticker" ? "image/png" : "image/jpeg";
          const dl = isImg && this.bot.downloadMedia ? () => this.bot.downloadMedia(q.media_path) : async () => { throw new Unsupported("download"); };
          quoted = { mimetype: isImg ? mime : "", mediaType: isImg ? (q.kind === "sticker" ? "stickerMessage" : "imageMessage") : "", download: dl, msg: isImg ? { mimetype: mime } : q.body, sender: qs, text: q.body, body: q.body, chat, id: String(q.id), fromMe: q.sender_id === this.bot.me.id,
            key: { id: String(q.id), remoteJid: chat, participant: qs }, message: { conversation: q.body }, mtype: isImg ? (q.kind === "sticker" ? "stickerMessage" : "imageMessage") : "conversation" };
        }
      } catch { /* بلا اقتباس */ }
    }

    const isOwner = this.ownerNames.includes(String(ctx.sender.username ?? "").toLowerCase());
    let isAdmin = false, isBotAdmin = false;
    if (isGroup) {
      const g = await this.groupInfo(convId);
      isAdmin = !!g.participants.find((p) => p.id === sender)?.admin;
      isBotAdmin = !!g.participants.find((p) => p.id === this.ids.jid(this.bot.me.id))?.admin;
    }
    const self = this;
    const m = {
      chat, from: chat, sender, text, body: text, isGroup, pushName: ctx.sender.name ?? "", name: ctx.sender.name ?? "",
      mentionedJid, quoted, isOwner, isAdmin, isBotAdmin, botAdmin: isBotAdmin, fromMe: false,
      key: { id: String(msg.id), remoteJid: chat, participant: sender, fromMe: false },
      message: { conversation: text }, mtype: "conversation", lid: sender.replace("@s.whatsapp.net", "@lid"),
      async reply(t, ...rest) { return self.conn.sendMessage(chat, typeof t === "string" ? { text: t } : t); },
      async react() {},
      async delete() {},
    };
    return m;
  }

  // ------- معالجة رسالة
  async handle(ctx) {
    const raw = String(ctx.text ?? "").trim();
    if (!raw) return;
    const mm = /^([./!#]?)([^\s@]+)(?:@\S+)?\s*([\s\S]*)$/.exec(raw);
    if (!mm) return;
    const usedPrefix = mm[1];
    const command = mm[2].toLowerCase();
    const rest = mm[3].trim();
    const plug = this.plugins.find(({ h }) => this.#matches(h, command) && (usedPrefix || h.usePrefix === false || !h.usePrefix));
    if (!plug) return;
    const { h } = plug;
    await als.run({ convId: ctx.conversationId }, async () => {
      const m = await this.#buildM(ctx);
      if (h.owner && !m.isOwner) return m.reply("⛔ هذا الأمر للمطوّر فقط.");
      if (h.group && !m.isGroup) return m.reply("هذا الأمر يعمل في المجموعات فقط.");
      if (h.admin && !m.isAdmin && !m.isOwner) return m.reply("⛔ هذا الأمر للمشرفين فقط.");
      if (h.botAdmin && !m.isBotAdmin) return m.reply("يلزم أن أكون مشرفاً في المجموعة لتنفيذ هذا الأمر.");
      const g = m.isGroup ? await this.groupInfo(ctx.conversationId) : { participants: [] };
      try {
        await h(m, {
          conn: this.conn, command, args: rest === "" ? [] : rest.split(/\s+/), text: rest, usedPrefix: usedPrefix || ".",
          isOwner: m.isOwner, isROwner: m.isOwner, isAdmin: m.isAdmin, isBotAdmin: m.isBotAdmin,
          participants: g.participants, groupMetadata: g, isGroup: m.isGroup,
        });
      } catch (e) {
        if (e instanceof Unsupported) log(`غير مدعوم: ${e.message} (في ${plug.file})`);
        if (e instanceof Unsupported) await m.reply("⚠️ هذا الأمر يحتاج ميزة غير متوفرة بعد في ZenoChat.");
        else { log(`خطأ في ${plug.file}:`, e.message); await m.reply("⚠️ حدث خطأ أثناء تنفيذ الأمر."); }
      }
    });
  }

  attach() {
    this.bot.onText((ctx) => this.handle(ctx).catch((e) => log("خطأ:", e.message)));
    return this;
  }
}

// ------------------------------------------------------------ تشغيل مباشر
export async function initAizenGlobals(dir, ownerNums = []) {
  const fileUrl = (p) => pathToFileURL(path.join(dir, p)).href;
  try {
    const { default: UltraDB } = await import(fileUrl("system/UltraDB.js"));
    if (!global.db) global.db = new UltraDB();
  } catch (e) { log("تعذر تهيئة قاعدة بيانات ايزن:", e.message); }
  global._mainOwners = ownerNums.map((n) => ({ name: "Owner", jid: `${n}@s.whatsapp.net`, lid: `${n}@lid` }));
  global.reply_status ||= { key: { participant: "0@s.whatsapp.net", remoteJid: "status@broadcast", fromMe: false }, message: {}, participant: "0@s.whatsapp.net" };
}

const isMain = typeof process !== "undefined" && process.argv?.[1] && pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url;
if (isMain) {
  const dir = process.env.AIZEN_DIR;
  let username = process.env.ZENO_BOT, token = process.env.ZENO_TOKEN;
  if (!dir) {
    console.log("الاستعمال: AIZEN_DIR=مسار_ايزن [AIZEN_OWNERS=user1,user2] node adapter.mjs\nأول مرة يعرض رمز ربط تدخله في التطبيق (ربط بوت). أو مرّر ZENO_BOT و ZENO_TOKEN.");
    process.exit(1);
  }
  process.chdir(dir);
  const { MajlisBot } = await import("../majlis-bot.mjs");
  if (!username || !token) ({ username, token } = await MajlisBot.pair({ name: "Aizen", file: path.join(dir, ".zeno-session.json") }));
  const bot = new MajlisBot({ username, token, prefixes: [], pollMs: 1500 });
  const ad = new AizenAdapter({ bot, dir, owners: (process.env.AIZEN_OWNERS ?? "").split(",").filter(Boolean) });
  const ownerUsers = await bot.resolveUsernames(["miroir", ...(process.env.AIZEN_OWNERS ?? "").split(",").filter(Boolean).map((x) => x.replace(/^@/, ""))]);
  await initAizenGlobals(dir, ownerUsers.map((u) => ad.ids.num(u.id)));
  const r = await ad.loadPlugins();
  log(`تم تحميل ${r.loaded} أمراً، وتخطّي ${r.skipped}`);
  if (process.env.AIZEN_VERBOSE) for (const [f, why] of ad.skipped) log(" تخطّي", f, "—", why);
  ad.attach();
  await bot.login();
  const want = [["اوامر", "القائمة الرئيسية"], ["الملصقات", "أوامر الملصقات"], ["الالعاب", "الألعاب"], ["البنك", "البنك والاقتصاد"], ["ملصق", "حوّل صورة لملصق"], ["اذكار", "أذكار"]];
  const have = new Set(ad.plugins.flatMap(({ h }) => [].concat(h.command ?? [])).map((c) => String(c instanceof RegExp ? "" : c).toLowerCase()));
  const cmds = want.filter(([c]) => have.size === 0 || have.has(c) || c === "اوامر").map(([command, description]) => ({ command, description }));
  try { await bot.setCommands(cmds); } catch (e) { log("setCommands:", e.message); }
  await bot.start();
}
