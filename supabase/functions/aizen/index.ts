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
const builtins: Record<string, A> = { "node:crypto": nodeCrypto, "node:path": nodePath, "node:fs": {} };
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

const lastUse = new Map<string, number>();

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  const { data: sec } = await admin.from("zune_secret").select("v").eq("k", "hook").maybeSingle();
  if (!sec || req.headers.get("x-zune-hook") !== sec.v) return json({ error: "unauthorized" }, 401);
  const body = await req.json().catch(() => ({}));
  const { data: msg } = await admin.from("messages").select("id,conversation_id,sender_id,body,kind").eq("id", body.message_id).maybeSingle();
  if (!msg || msg.kind !== "text" || !msg.body) return json({ ok: true });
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
    mentionedJid: mentioned, quoted: null, key: { id: String(msg.id), remoteJid: conv.id, fromMe: false, participant: senderJid }, message: { conversation: text },
    reply: async (t: string) => { await sendText(conv.id, t); return { key: { id: "sent" } }; }, react: async () => {},
  };
  const conn = makeConn(conv.id);
  const ctxBase = { conn, Api, bot: { config: { owners: [...OWNERS] }, username: BOT }, config: { owners: [...OWNERS] }, isOwner, isAdmin: isOwner, isBotAdmin: true };

  const work = (async () => {
    // خطافات before (إجابات الألعاب…)
    for (const p of list) {
      if (typeof p.handler.before !== "function") continue;
      try { await p.handler.before({ ...m, text }, ctxBase); } catch (e) { console.error("before", p.file, String(e).slice(0, 100)); }
    }
    let p = (usedPrefix ? byCommand.get(command) : noPrefix.get(command));
    if (usedPrefix && p && !p.usePrefix && !PREFIXES.includes(usedPrefix)) p = undefined;
    if (!p) {
      if (usedPrefix && ["menu", "اوامر", "الاوامر", "قائمة", "help", "مساعدة"].includes(command)) return await menu(list, rest.toLowerCase(), usedPrefix, conv.id);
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

async function menu(list: P[], want: string, prefix: string, conv: string) {
  const byCat = new Map<string, P[]>();
  for (const p of list) { if (!byCat.has(p.category)) byCat.set(p.category, []); byCat.get(p.category)!.push(p); }
  if (want && byCat.has(want)) {
    const lines = byCat.get(want)!.map((p) => `• ${p.usage.length ? p.usage.join(" ، ") : p.commands[0]}`);
    return await sendText(conv, `قسم ${want}:\n${[...new Set(lines)].join("\n")}\n\nمثال: ${prefix}${byCat.get(want)![0].commands[0]}`);
  }
  const cats = [...byCat.entries()].map(([c, ps]) => `• ${c} (${ps.length})`);
  return await sendText(conv, `أيزن — ${new Set(list.flatMap((p) => p.commands)).size} أمراً\nالأقسام:\n${cats.join("\n")}\n\nاكتب ${prefix}menu اسم_القسم لعرض أوامره.`);
}
