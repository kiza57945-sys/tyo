// إطار بوتات مجلس — بلا مكتبات خارجية، يحتاج Node.js 18 أو أحدث.
//
//   import { MajlisBot } from "./majlis-bot.mjs";
//   const bot = new MajlisBot({ username: "helper_bot", token: "المفتاح" });
//   bot.command("ping", (ctx) => ctx.reply("pong"));
//   bot.start();

const DEFAULT_URL = "https://wewfvzshhbtyudngjjda.supabase.co";
const DEFAULT_KEY = "sb_publishable_SlVHomOc76kbgTA1xt_XIQ_YdgUGdHJ"; // مفتاح عام، وليس سرياً
const MAX_BODY = 4000;

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export class MajlisBot {
  /**
   * @param {object} o
   * @param {string} o.username  اسم البوت (ينتهي بـ _bot)
   * @param {string} o.token     المفتاح السري الذي ظهر عند إنشاء البوت
   * @param {string} [o.url]     رابط الخادم
   * @param {string} [o.key]     المفتاح العام للخادم
   * @param {number} [o.pollMs]  فاصل الاستعلام بالمللي ثانية (الافتراضي 2000)
   * @param {string[]} [o.prefixes] بادئات الأوامر (الافتراضي ["/"])
   * @param {boolean} [o.answerBots] هل يرد على بوتات أخرى؟ (الافتراضي لا، لتفادي الحلقات)
   * @param {(msg:string)=>void} [o.log]
   */
  constructor(o) {
    if (!o?.username || !o?.token) throw new Error("username و token مطلوبان");
    this.username = o.username.toLowerCase();
    this.token = o.token;
    this.url = (o.url ?? DEFAULT_URL).replace(/\/$/, "");
    this.key = o.key ?? DEFAULT_KEY;
    this.pollMs = o.pollMs ?? 2000;
    this.answerBots = o.answerBots ?? false;
    this.prefixes = o.prefixes ?? ["/"];
    this.convCache = new Map();
    this.nameCache = new Map();
    this.log = o.log ?? ((m) => console.log(`[${new Date().toISOString()}] ${m}`));
    this.commands = new Map();
    this.textHandlers = [];
    this.buttonHandlers = [];
    this.lastCb = 0;
    this.access = "";
    this.refresh = "";
    this.expiresAt = 0;
    this.me = null;
    this.lastId = 0;
    this.running = false;
  }

  /**
   * ربط بنمط الواتساب: يعرض رمزاً من 6 خانات، أدخله في التطبيق (⋮ ← ربط بوت).
   * يحفظ الجلسة في ملف ويعيد استعمالها لاحقاً. يرجع {username, token}.
   */
  static async pair({ name = "Bot", url = DEFAULT_URL, key = DEFAULT_KEY, file = ".zeno-session.json", log = console.log } = {}) {
    const fs = await import("node:fs");
    try { const j = JSON.parse(fs.readFileSync(file, "utf8")); if (j.username && j.token) return j; } catch {}
    url = url.replace(/\/$/, "");
    const call = async (b) => {
      const r = await fetch(`${url}/functions/v1/bot-pair`, { method: "POST", headers: { "Content-Type": "application/json", apikey: key }, body: JSON.stringify(b) });
      return r.json().catch(() => ({}));
    };
    const q = await call({ action: "request", name });
    if (!q.code) throw new Error("تعذر طلب رمز الربط: " + (q.error ?? ""));
    log(`\nرمز الربط:  ${q.code}\nفي ZenoChat: الشاشة الرئيسية ⋮ ← ربط بوت ← أدخل الرمز (صالح 10 دقائق)\n`);
    for (;;) {
      await new Promise((r) => setTimeout(r, 2000));
      const p = await call({ action: "poll", secret: q.secret });
      if (p.expired) throw new Error("انتهى الرمز، أعد التشغيل");
      if (p.ok) {
        const j = { username: p.username, token: p.token };
        fs.writeFileSync(file, JSON.stringify(j), { mode: 0o600 });
        log("تم الربط: @" + p.username);
        return j;
      }
    }
  }

  /** أمر يبدأ بشرطة مائلة: bot.command("ping", ctx => ...) — يعمل بالعربية أيضاً: "مساعدة" */
  command(name, handler, description) {
    const k = name.replace(/^\//, "").toLowerCase();
    this.commands.set(k, handler);
    if (description !== undefined) (this.descriptions ??= new Map()).set(k, String(description));
    return this;
  }

  /** يرسل قائمة أوامر البوت للتطبيق ليعرضها للمستخدمين. يُستدعى تلقائياً عند start()
   *  إذا مررت وصفاً لأمر واحد على الأقل: bot.command("ping", h, "اختبار الاتصال"). يرجع عدد الأوامر المحفوظة. */
  async setCommands(list) {
    const cmds = (list ?? [...(this.descriptions ?? new Map()).keys()].map((c) => ({ command: c, description: this.descriptions.get(c) })));
    const r = await this.#fetch("/rest/v1/rpc/bot_set_commands", { method: "POST", body: { cmds } });
    return r.ok ? Number(r.data) : 0;
  }

  /** معالج لضغطات الأزرار: bot.onButton(ctx => ctx.reply(ctx.data)) */
  onButton(handler) {
    this.buttonHandlers.push(handler);
    return this;
  }

  /** معالج للرسائل العادية التي ليست أوامر */
  onText(handler) {
    this.textHandlers.push(handler);
    return this;
  }

  // ------------------------------------------------------------ الاتصال

  async #fetch(path, { method = "GET", body, auth = true } = {}) {
    const headers = { apikey: this.key, "Content-Type": "application/json" };
    if (auth) {
      await this.#ensureToken();
      headers.Authorization = `Bearer ${this.access}`;
    }
    let res = await fetch(this.url + path, { method, headers, body: body ? JSON.stringify(body) : undefined });
    if (res.status === 401 && auth) {
      await this.#login(true);
      headers.Authorization = `Bearer ${this.access}`;
      res = await fetch(this.url + path, { method, headers, body: body ? JSON.stringify(body) : undefined });
    }
    const text = await res.text();
    let data = null;
    try { data = text ? JSON.parse(text) : null; } catch { /* ليس JSON */ }
    return { ok: res.ok, status: res.status, data };
  }

  async #takeTokens(res) {
    if (!res.ok || !res.data?.access_token) return false;
    this.access = res.data.access_token;
    this.refresh = res.data.refresh_token ?? "";
    this.expiresAt = Date.now() + (res.data.expires_in ?? 3600) * 1000;
    return true;
  }

  async #login(force = false) {
    if (!force && this.refresh) {
      const r = await this.#fetch("/auth/v1/token?grant_type=refresh_token", {
        method: "POST", body: { refresh_token: this.refresh }, auth: false });
      if (await this.#takeTokens(r)) return;
    }
    const r = await this.#fetch("/auth/v1/token?grant_type=password", {
      method: "POST", body: { email: `${this.username}@users.majlis.app`, password: this.token }, auth: false });
    if (!(await this.#takeTokens(r))) {
      throw new Error(r.status === 400 || r.status === 401
        ? "فشل الدخول: تأكد من اسم البوت والمفتاح (قد يكون المفتاح قد استُبدل)"
        : `فشل الدخول (${r.status})`);
    }
  }

  async #ensureToken() {
    if (!this.access) return this.#login();
    if (Date.now() > this.expiresAt - 60_000) await this.#login();
  }

  // ------------------------------------------------------------ الإرسال

  /** يرسل نصاً إلى محادثة، وينقسم تلقائياً إن تجاوز الحد */
  /** يطبّع الأزرار: [[{text,data}]] صفوف (≤8 صفوف، ≤4 بالصف). يقبل أيضاً مصفوفة مسطحة */
  static buttons(b) {
    if (!Array.isArray(b) || !b.length) return undefined;
    const rows = (Array.isArray(b[0]) ? b : b.map((x) => [x])).slice(0, 8)
      .map((row) => row.slice(0, 4).map((x) => ({ text: String(x.text).slice(0, 40), data: String(x.data).slice(0, 64) })));
    return rows;
  }

  /** استعلام REST مباشر (للمكتبات المبنية فوق الإطار): await bot.api("/rest/v1/...") */
  async login() { if (!this.me) await this.#login(); return this.me; }
  async api(path, opts) { return this.#fetch(path, opts); }

  /** يرسل نصاً (opts.buttons اختياري، يُرفق بآخر جزء) */
  async send(conversationId, text, opts = {}) {
    const s = String(text);
    const buttons = MajlisBot.buttons(opts.buttons);
    for (let i = 0; i < s.length || i === 0; i += MAX_BODY) {
      const part = s.slice(i, i + MAX_BODY);
      if (part.trim() === "") return;
      const last = i + MAX_BODY >= s.length;
      const body = { conversation_id: conversationId, body: part };
      if (buttons && last) body.buttons = buttons;
      const r = await this.#fetch("/rest/v1/messages", { method: "POST", body });
      if (!r.ok) throw new Error(`تعذر الإرسال (${r.status})`);
    }
  }

  /** يرسل صورة أو ملصقاً (PNG/JPEG) كبايتات: kind = "image" | "sticker" */
  async sendMedia(conversationId, bytes, { kind = "image", mime = "image/png", caption = "" } = {}) {
    await this.#ensureToken();
    const ext = mime.includes("png") ? "png" : mime.includes("webp") ? "webp" : mime.includes("gif") ? "gif" : "jpg";
    const path = `${conversationId}/${kind === "sticker" ? "stk" : this.me.id}-${Date.now()}.${ext}`;
    const up = await fetch(`${this.url}/storage/v1/object/chat-media/${path}`, {
      method: "POST", body: bytes,
      headers: { apikey: this.key, Authorization: `Bearer ${this.access}`, "Content-Type": mime, "x-upsert": "true" },
    });
    if (!up.ok) throw new Error(`تعذر رفع الوسائط (${up.status})`);
    const r = await this.#fetch("/rest/v1/messages", { method: "POST",
      body: { conversation_id: conversationId, body: String(caption).slice(0, 1000), kind, media_path: path } });
    if (!r.ok) throw new Error(`تعذر الإرسال (${r.status})`);
  }

  /** ينزّل وسائط رسالة (media_path في chat-media) كبايتات */
  async downloadMedia(mediaPath) {
    await this.#ensureToken();
    const r = await fetch(`${this.url}/storage/v1/object/authenticated/chat-media/${mediaPath}`, {
      headers: { apikey: this.key, Authorization: `Bearer ${this.access}` } });
    if (!r.ok) throw new Error(`تعذر تنزيل الوسائط (${r.status})`);
    return Buffer.from(await r.arrayBuffer());
  }

  // ------------------------------------------------------------ المعالجة

  #parse(body) {
    const t = body.trim();
    const pre = this.prefixes.find((p) => t.startsWith(p));
    if (!pre) return null;
    const m = /^([^\s@]+)(?:@(\S+))?\s*([\s\S]*)$/.exec(t.slice(pre.length));
    if (!m) return null;
    const target = m[2]?.toLowerCase();
    if (target && target !== this.username) return { other: true }; // موجه لبوت آخر
    const rest = m[3].trim();
    return { name: m[1].toLowerCase(), prefix: pre, rest, args: rest === "" ? [] : rest.split(/\s+/) };
  }

  /** معلومات محادثة (فردية أم مجموعة، واسمها) مع تخزين مؤقت */
  async conversation(id) {
    if (this.convCache.has(id)) return this.convCache.get(id);
    const r = await this.#fetch(`/rest/v1/conversations?id=eq.${id}&select=id,is_group,name`);
    const c = r.data?.[0] ?? { id, is_group: false, name: null };
    this.convCache.set(id, c);
    return c;
  }

  /** يحوّل أسماء مستخدمين إلى حسابات {id, username, display_name}. المجهول يُتجاهل */
  async resolveUsernames(names) {
    const out = [];
    const missing = [];
    for (const n of new Set(names.map((x) => x.toLowerCase()))) {
      if (this.nameCache.has(n)) out.push(this.nameCache.get(n)); else missing.push(n);
    }
    if (missing.length) {
      const list = missing.filter((n) => /^[a-z0-9_]{3,20}$/.test(n)).map((n) => `"${n}"`).join(",");
      if (list) {
        const r = await this.#fetch(`/rest/v1/profiles?username=in.(${list})&select=id,username,display_name,is_bot`);
        for (const u of r.data ?? []) { this.nameCache.set(u.username, u); out.push(u); }
      }
    }
    return out;
  }

  async #handle(msg) {
    const sender = msg.profiles ?? {};
    if (msg.sender_id === this.me.id) return;
    if (sender.is_bot && !this.answerBots) return;
    const cmd = this.#parse(msg.body);
    const ctx = {
      bot: this,
      message: msg,
      text: msg.body,
      conversationId: msg.conversation_id,
      sender: { id: msg.sender_id, username: sender.username, name: sender.display_name, isBot: !!sender.is_bot },
      reply: (t, o) => this.send(msg.conversation_id, t, o),
    };
    try {
      if (cmd?.other) return;
      if (cmd) {
        ctx.command = cmd.name;
        ctx.prefix = cmd.prefix;
        ctx.args = cmd.args;
        ctx.rest = cmd.rest;
        const h = this.commands.get(cmd.name);
        if (h) return await h(ctx);
        if (this.commands.has("*")) return await this.commands.get("*")(ctx);
        return;
      }
      for (const h of this.textHandlers) await h(ctx);
    } catch (e) {
      this.log(`خطأ في معالجة رسالة ${msg.id}: ${e.message}`);
    }
  }

  async #poll() {
    const sel = "id,conversation_id,sender_id,body,created_at,profiles(username,display_name,is_bot)";
    const r = await this.#fetch(`/rest/v1/messages?select=${sel}&id=gt.${this.lastId}&order=id.asc&limit=100`);
    if (!r.ok) throw new Error(`تعذر جلب الرسائل (${r.status})`);
    for (const m of r.data ?? []) {
      this.lastId = Math.max(this.lastId, Number(m.id));
      await this.#handle(m);
    }
  }

  async #pollButtons() {
    if (!this.buttonHandlers.length) return;
    const sel = "id,message_id,conversation_id,user_id,data,user:profiles!user_id(username,display_name,is_bot)";
    const r = await this.#fetch(`/rest/v1/bot_callbacks?select=${sel}&id=gt.${this.lastCb}&order=id.asc&limit=50`);
    if (!r.ok) return;
    for (const c of r.data ?? []) {
      this.lastCb = Math.max(this.lastCb, Number(c.id));
      const ctx = {
        bot: this, data: c.data, messageId: c.message_id, conversationId: c.conversation_id,
        sender: { id: c.user_id, username: c.user?.username, name: c.user?.display_name },
        reply: (t, o) => this.send(c.conversation_id, t, o),
      };
      try { for (const h of this.buttonHandlers) await h(ctx); }
      catch (e) { this.log(`خطأ في زر ${c.id}: ${e.message}`); }
    }
  }

  async #loadMe() {
    const uid = JSON.parse(Buffer.from(this.access.split(".")[1], "base64url").toString()).sub;
    const r = await this.#fetch(`/rest/v1/profiles?id=eq.${uid}&select=id,username,display_name,is_bot,bot_owner`);
    if (!r.ok || !r.data?.[0]) throw new Error("تعذر قراءة ملف البوت");
    if (!r.data[0].is_bot) throw new Error("هذا الحساب ليس بوتاً");
    this.me = r.data[0];
  }

  /** يبدأ الاستماع. لا يرد على الرسائل القديمة، فقط الجديدة بعد التشغيل */
  async start() {
    await this.#login();
    await this.#loadMe();
    const r = await this.#fetch("/rest/v1/messages?select=id&order=id.desc&limit=1");
    this.lastId = Number(r.data?.[0]?.id ?? 0);
    const cb = await this.#fetch("/rest/v1/bot_callbacks?select=id&order=id.desc&limit=1");
    this.lastCb = Number(cb.data?.[0]?.id ?? 0);
    this.running = true;
    if (this.descriptions?.size) {
      const n = await this.setCommands();
      this.log(n ? `تم نشر ${n} أمر في قائمة التطبيق` : "تعذر نشر الأوامر في التطبيق");
    }
    await this.printLinkCode();
    this.log(`البوت @${this.me.username} يعمل. الأوامر: ${[...this.commands.keys()].map((c) => "/" + c).join(" ")}`);
    let fails = 0;
    while (this.running) {
      try {
        await this.#poll();
        await this.#pollButtons();
        fails = 0;
        await sleep(this.pollMs);
      } catch (e) {
        fails++;
        const wait = Math.min(30_000, 1000 * 2 ** Math.min(fails, 5));
        this.log(`${e.message} — إعادة المحاولة بعد ${wait / 1000} ثانية`);
        await sleep(wait);
      }
    }
  }

  /** يولّد كود ربط (6 خانات، 10 دقائق) ويطبعه: أدخله في التطبيق ⋮ ← ربط بوت */
  async linkCode() {
    const r = await this.#fetch("/rest/v1/rpc/bot_link_code", { method: "POST", body: { bot: this.me.username } });
    return r.ok && typeof r.data === "string" ? r.data : null;
  }

  async printLinkCode() {
    const code = await this.linkCode();
    if (!code) return this.log("تعذر توليد كود الربط");
    console.log(`\n┌──────────────────────────────┐\n│  كود ربط البوت @${this.me.username}\n│\n│        ${code.split("").join("  ")}\n│\n│  التطبيق ⋮ ← ربط بوت ← أدخل الكود\n│  (صالح 10 دقائق، لمرة واحدة)\n└──────────────────────────────┘\n`);
  }

  stop() { this.running = false; }
}
