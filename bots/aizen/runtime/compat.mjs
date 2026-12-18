// طبقة توافق: تشغّل إضافات AIZEN (نمط handler(m, { conn, text, ... })) داخل بوت مجلس.
//
// ما تدعمه: m.reply وm.chat وm.sender وm.text وm.pushName وm.isGroup وm.isOwner وm.mentionedJid (من @username)،
//           وconn.sendMessage للنصوص (والصور تُحوَّل إلى وصفها النصي) وconn.msgUrl، وglobal.db.
// ما لا تدعمه: إدارة المجموعات، والوسائط (صور/صوت/ملصقات)، والأزرار، وقنوات واتساب.
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

// ---------------------------------------------------------------- تحميل الإضافات

function* walk(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) yield* walk(p);
    else if (/\.(js|mjs)$/.test(e.name)) yield p;
  }
}

/** يحمّل كل الإضافات في مجلد. يرجع { plugins, failed } */
export async function loadPlugins(dir) {
  const plugins = [];
  const failed = [];
  for (const file of walk(dir)) {
    const rel = path.relative(dir, file);
    try {
      const mod = await import(pathToFileURL(file).href);
      const h = mod.default;
      if (typeof h !== "function") continue; // ملف مساعد (مثل db.js) وليس أمراً
      const commands = (Array.isArray(h.command) ? h.command : h.command ? [h.command] : [])
        .map((c) => String(c).toLowerCase());
      if (commands.length === 0) continue;
      if (h.disabled) continue;
      plugins.push({
        file: rel,
        handler: h,
        commands,
        category: String(h.category ?? path.dirname(rel).split(path.sep)[0] ?? "other"),
        usage: Array.isArray(h.usage) ? h.usage : h.usage ? [h.usage] : [],
        cooldown: Number(h.cooldown ?? 0),
        usePrefix: h.usePrefix !== false,
        ownerOnly: !!(h.owner || h.rowner),
        groupOnly: !!h.group,
      });
    } catch (e) {
      failed.push({ file: rel, error: String(e.message ?? e).split("\n")[0].slice(0, 160) });
    }
  }
  return { plugins, failed };
}

// ---------------------------------------------------------------- تنسيق النص

/** مجلس لا يعرض تنسيق واتساب، فنزيل علاماته: *عريض* و ```ثابت``` */
export function cleanText(t) {
  return String(t ?? "")
    .replace(/```/g, "")
    .replace(/\*([^*\n]+)\*/g, "$1")
    .replace(/^> ?/gm, "")
    .trim();
}

// ---------------------------------------------------------------- m و conn

const MENTION_RE = /@([a-zA-Z0-9_]{3,20})/g;

async function makeMessage(bot, ctx, owners, prefix) {
  const conv = await bot.conversation(ctx.conversationId);
  const uname = (ctx.sender.username ?? ctx.sender.id).toLowerCase();
  const sender = `${uname}@majlis`;
  const mentioned = [];
  const names = [...String(ctx.text).matchAll(MENTION_RE)].map((x) => x[1]);
  if (names.length) {
    for (const u of await bot.resolveUsernames(names)) {
      if (u.username !== uname) mentioned.push(`${u.username}@majlis`);
    }
  }
  const reply = (t) => ctx.reply(cleanText(t));
  return {
    id: ctx.message.id,
    chat: ctx.conversationId,
    sender,
    from: sender,
    pushName: ctx.sender.name ?? uname,
    name: ctx.sender.name ?? uname,
    text: ctx.rest ?? ctx.text,
    body: ctx.text,
    prefix,
    isGroup: !!conv.is_group,
    isOwner: owners.has(uname),
    isAdmin: owners.has(uname),
    isBotAdmin: true,
    fromMe: false,
    mentionedJid: mentioned,
    quoted: null,
    key: { id: String(ctx.message.id), remoteJid: ctx.conversationId, fromMe: false, participant: sender },
    message: { conversation: ctx.text },
    reply: async (t) => { await reply(t); return { key: { id: "sent" } }; },
    react: async () => {}, // لا يوجد تفاعل بالإيموجي في مجلس
  };
}

function makeConn(bot, ctx) {
  const unsupported = (name) => async () => {
    throw new Error(`conn.${name} غير مدعوم في مجلس`);
  };
  const base = {
    user: { id: `${bot.username}@majlis`, name: bot.username },
    async sendMessage(chat, content = {}) {
      // نص، أو وصف الصورة/الفيديو إن وُجد. لا نُرسل وسائط.
      const text = content.text ?? content.caption ?? content.contentText ?? null;
      if (text == null || String(text).trim() === "") return { key: { id: "skipped" } };
      await bot.send(chat, cleanText(text));
      return { key: { id: "sent" } };
    },
    async msgUrl(chat, text) {
      await bot.send(chat, cleanText(text));
      return { key: { id: "sent" } };
    },
    async getName(jid) { return String(jid).split("@")[0]; },
  };
  return new Proxy(base, {
    get(t, k) {
      if (k in t) return t[k];
      if (typeof k === "symbol" || k === "then") return undefined;
      return unsupported(String(k));
    },
  });
}

// ---------------------------------------------------------------- الربط بالبوت

/**
 * يسجّل إضافات AIZEN على بوت مجلس.
 * @param {import("../../majlis-bot.mjs").MajlisBot} bot
 * @param {object} o
 * @param {Array} o.plugins     ناتج loadPlugins
 * @param {Set<string>} o.owners  أسماء مستخدمي المالكين (صغيرة)
 * @param {(msg:string)=>void} [o.log]
 */
export function attach(bot, { plugins, owners = new Set(), log = console.log }) {
  const byCommand = new Map();
  const noPrefix = new Map();
  for (const p of plugins) {
    for (const c of p.commands) {
      byCommand.set(c, p);
      if (!p.usePrefix) noPrefix.set(c, p);
    }
  }
  const lastUse = new Map();
  const hooks = plugins.filter((p) => typeof p.handler.before === "function");

  async function run(p, ctx, command, prefix) {
    const uname = (ctx.sender.username ?? ctx.sender.id).toLowerCase();
    if (p.ownerOnly && !owners.has(uname)) return ctx.reply("هذا الأمر للمالك فقط.");
    if (p.cooldown > 0) {
      const k = `${uname}:${command}`;
      const now = Date.now();
      if (now - (lastUse.get(k) ?? 0) < p.cooldown) return;
      lastUse.set(k, now);
    }
    const m = await makeMessage(bot, ctx, owners, prefix);
    if (p.groupOnly && !m.isGroup) return ctx.reply("هذا الأمر يعمل في المجموعات فقط.");
    const conn = makeConn(bot, ctx);
    const text = ctx.rest ?? "";
    try {
      await p.handler(m, {
        conn, bot: { config: { owners: [...owners] }, username: bot.username },
        text, args: text === "" ? [] : text.split(/\s+/), command, usedPrefix: prefix ?? "",
        isOwner: m.isOwner, isAdmin: m.isAdmin, isBotAdmin: true,
      });
    } catch (e) {
      log(`خطأ في الأمر ${command} (${p.file}): ${e.message}`);
      await ctx.reply(`تعذر تنفيذ الأمر: ${String(e.message).slice(0, 120)}`).catch(() => {});
    }
  }

  for (const [name, p] of byCommand) {
    if (!p.usePrefix) continue;
    bot.command(name, (ctx) => run(p, ctx, ctx.command, ctx.prefix));
  }

  // رسائل عادية (ليست أوامر): خطافات before (مثل إجابات الألعاب)، ثم أوامر بلا بادئة
  if (noPrefix.size || hooks.length) {
    bot.onText(async (ctx) => {
      if (hooks.length) {
        const m = await makeMessage(bot, ctx, owners, "");
        const conn = makeConn(bot, ctx);
        for (const h of hooks) {
          try { await h.handler.before(m, { conn, bot: { config: { owners: [...owners] } }, isOwner: m.isOwner }); }
          catch (e) { log(`خطأ في before (${h.file}): ${e.message}`); }
        }
      }
      const [first, ...rest] = ctx.text.trim().split(/\s+/);
      const p = noPrefix.get(first?.toLowerCase());
      if (!p) return;
      ctx.rest = rest.join(" ");
      ctx.args = rest;
      return run(p, ctx, first.toLowerCase(), "");
    });
  }

  // قائمة تلقائية بدل قوائم النسخة الأصلية
  const byCat = new Map();
  for (const p of plugins) {
    if (!byCat.has(p.category)) byCat.set(p.category, []);
    byCat.get(p.category).push(p);
  }
  const menu = async (ctx) => {
    const want = (ctx.args[0] ?? "").toLowerCase();
    if (want && byCat.has(want)) {
      const lines = byCat.get(want).map((p) => `• ${p.usage.length ? p.usage.join(" ، ") : p.commands[0]}`);
      return ctx.reply(`قسم ${want}:\n${[...new Set(lines)].join("\n")}\n\nمثال: ${ctx.prefix ?? "/"}${byCat.get(want)[0].commands[0]}`);
    }
    const cats = [...byCat.entries()].map(([c, ps]) => `• ${c} (${ps.length})`);
    return ctx.reply(`الأقسام:\n${cats.join("\n")}\n\nاكتب ${ctx.prefix ?? "/"}menu اسم_القسم لعرض أوامره.`);
  };
  for (const n of ["menu", "اوامر", "الاوامر", "قائمة", "help", "مساعدة"]) {
    if (!byCommand.has(n)) bot.command(n, menu);
  }
  return { commands: byCommand.size, categories: byCat.size };
}
