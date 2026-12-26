import { admin } from "./db.ts";
import { systemPrompt, BOT_README } from "./prompt.ts";
import { pinSearch, fetchBytes } from "./pin.ts";

const THINK_RULE = "\n\nمسار التفكير: ابدأ ردّك دائماً بكتلة <<<THINK>>> تشرح فيها بإيجاز (من 2 إلى 5 نقاط قصيرة) كيف فهمت السؤال وما الخطوات والاعتبارات التي أوصلتك للجواب، ثم <<<ENDTHINK>>>، ثم اكتب الجواب النهائي مباشرة. لا تكرر الجواب داخل كتلة التفكير.";
const PIN = /^\s*(?:@zeno(?:_ai)?\s+)?\/?(pin|pinterest|بينترست|بنترست|بينتريست)\s+([\s\S]+)/i;
const stripThink = (t: string) => t.replace(/\n*\[\[think\]\][\s\S]*?\[\[\/think\]\]/g, "");
import { strToU8, zipSync } from "npm:fflate@0.8.2";
import { textAI, imageAI, type Msg } from "./providers.ts";
import { webSearch, pageText, SEARCH_CMD, NEEDS_WEB, type Hit } from "./search.ts";

const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, content-type, apikey, x-client-info" };
const json = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { ...CORS, "Content-Type": "application/json" } });

const LIMITS = { text: 40, image: 10 };
const FILE_RE = /<<<FILE\s+([^\n>]+?)\s*>>>\r?\n?([\s\S]*?)\r?\n?<<<END>>>/g;
const cleanPath = (p: string) => p.trim().replace(/\\/g, "/").replace(/^\/+/, "").split("/").filter((x) => x && x !== "." && x !== "..").join("/").replace(/[^\p{L}\p{N}_.\-\/ ]/gu, "_").slice(0, 120);

function extractFiles(text: string): { rest: string; files: { path: string; data: string }[] } {
  const files: { path: string; data: string }[] = [];
  const rest = text.replace(FILE_RE, (_all, p: string, d: string) => {
    const path = cleanPath(p);
    if (path && files.length < 60) files.push({ path, data: d });
    return "";
  }).replace(/\n{3,}/g, "\n\n").trim();
  const open = rest.match(/<<<FILE\s+([^\n>]+?)\s*>>>\r?\n?([\s\S]*)$/);
  if (open) {
    const path = cleanPath(open[1]);
    if (path && open[2].trim()) files.push({ path, data: open[2] });
    return { rest: rest.slice(0, open.index).trim(), files };
  }
  return { rest, files };
}

const IMAGINE = /^\s*(?:@zeno(?:_ai)?\s+)?\/?(imagine|ارسم|صورة|صوره)\s+([\s\S]+)/i;
const STICKER = /^\s*(?:@zeno(?:_ai)?\s+)?\/?(sticker|ملصق)\s+([\s\S]+)/i;
const ASK = /^\s*(?:@zeno(?:_ai)?|\/zeno)\s*([\s\S]*)/i;
const WANTS_FILE = /(ملف|مشروع|zip|project|\.gd|\.json|\.csv|\.txt|\.py|\.js|\.html|سكربت|script|godot|غودوت|file|بوت|bot)/i;
const UNSAFE = /child_process|eval\(|process\.exit|rmSync|unlinkSync|writeFileSync|execSync/;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
  try {
    const jwt = (req.headers.get("authorization") ?? "").replace(/^Bearer /i, "");
    const { data: ud } = await admin.auth.getUser(jwt);
    const uid = ud?.user?.id;
    if (!uid) return json({ error: "unauthorized" }, 401);
    const { message_id } = await req.json();

    const { data: msg } = await admin.from("messages").select("id,conversation_id,sender_id,body,kind").eq("id", message_id).maybeSingle();
    if (!msg || msg.sender_id !== uid || msg.kind !== "text") return json({ ok: false, reason: "not_applicable" });
    const { data: me } = await admin.from("profiles").select("banned,display_name").eq("id", uid).single();
    if (me?.banned) return json({ error: "banned" }, 403);
    const { data: zeno } = await admin.from("profiles").select("id").eq("username", "zeno_ai").single();
    if (!zeno) return json({ error: "zeno missing" }, 500);

    const { data: members } = await admin.from("conversation_members").select("user_id").eq("conversation_id", msg.conversation_id);
    const ids = (members ?? []).map((m) => m.user_id);
    if (!ids.includes(uid)) return json({ error: "forbidden" }, 403);
    const { data: conv } = await admin.from("conversations").select("kind").eq("id", msg.conversation_id).single();
    const direct = conv?.kind === "direct" && ids.includes(zeno.id);

    const body: string = msg.body;
    const say = async (text: string) => { await admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zeno.id, body: text.slice(0, 3800), kind: "text" }); };

    let mode: "image" | "sticker" | "text" | "pin" | null = null; let prompt = "";
    let forceWeb = false;
    let m: RegExpMatchArray | null;
    if ((m = body.match(PIN))) { mode = "pin"; prompt = m[2].trim().slice(0, 100); }
    else if ((m = body.match(STICKER))) { mode = "sticker"; prompt = m[2]; }
    else if ((m = body.match(IMAGINE))) { mode = "image"; prompt = m[2]; }
    else if ((m = body.match(SEARCH_CMD))) { mode = "text"; prompt = m[2]; forceWeb = true; }
    else if ((m = body.match(ASK))) { mode = "text"; prompt = m[1] || "مرحباً"; }
    else if (direct) { mode = "text"; prompt = body; }
    if (!mode) return json({ ok: false, reason: "not_for_zeno" });

    const since = new Date(Date.now() - 3600_000).toISOString();
    const kind = mode === "text" ? "text" : "image";
    const { count } = await admin.from("ai_usage").select("id", { count: "exact", head: true }).eq("user_id", uid).eq("kind", kind).gte("created_at", since);
    if ((count ?? 0) >= LIMITS[kind]) {
      await say(kind === "text" ? "وصلت للحد المسموح من الأسئلة هذه الساعة. جرّب بعد قليل ⏳" : "وصلت للحد المسموح من الصور هذه الساعة. جرّب بعد قليل ⏳");
      return json({ ok: true, limited: true });
    }
    await admin.from("ai_usage").insert({ user_id: uid, kind });

    try {
      if (mode === "text") {
        const { data: hist } = await admin.from("messages").select("sender_id,body,kind,profiles(display_name)")
          .eq("conversation_id", msg.conversation_id).eq("kind", "text").lte("id", msg.id).order("id", { ascending: false }).limit(20);
        const msgs = (hist ?? []).reverse().map((h: any) => h.sender_id === zeno.id
          ? { role: "assistant", content: stripThink(h.body) }
          : { role: "user", content: (conv?.kind === "direct" ? "" : `${h.profiles?.display_name ?? "مستخدم"}: `) + stripThink(h.body).replace(ASK, "$1") });
        msgs[msgs.length - 1] = { role: "user", content: prompt };

        let web = ""; let hits: Hit[] = [];
        const urls = (prompt.match(/https?:\/\/[^\s]+/g) ?? []).slice(0, 2);
        if (urls.length) {
          const pages = (await Promise.all(urls.map(async (u) => { const t = await pageText(u, 3500); return t ? `[${u}]\n${t}` : ""; }))).filter(Boolean);
          if (pages.length) web = "\n\nمحتوى الروابط التي أرسلها المستخدم (لخّصها أو أجب منها):\n" + pages.join("\n\n");
        } else if (forceWeb || NEEDS_WEB.test(prompt)) {
          const r = await webSearch(prompt.replace(/^\s*(ابحث عن|ابحث|دور على|search)\s+/i, "").slice(0, 160));
          hits = r.hits;
          if (r.ctx) web = `\n\nنتائج بحث حديثة من الإنترنت (استعملها للإجابة وأشر إلى رقم المصدر مثل [1] عند الاقتباس، ولا تخترع ما ليس فيها):\n${r.ctx}`;
          else if (forceWeb) web = "\n\nحاول المستخدم البحث لكن لم تظهر نتائج. قل له ذلك بصراحة وأجب بما تعرفه مع التنبيه أنه قد يكون قديماً.";
        }
        const wantsFile = WANTS_FILE.test(prompt);
        const raw = await textAI([{ role: "system", content: systemPrompt(String(me?.display_name ?? "مستخدم"), web) + (wantsFile ? "" : THINK_RULE) }, ...msgs], wantsFile ? 6000 : 1000);
        const { rest, files } = extractFiles(raw);

        if (files.length) {
          let data: Uint8Array; let name: string; let mime: string;
          const isBot = files.some((f) => f.path === "index.mjs" && f.data.includes("MajlisBot"));
          if (isBot) {
            if (files.some((f) => UNSAFE.test(f.data))) throw new Error("unsafe_code");
            if (!files.some((f) => f.path === "majlis-bot.mjs")) {
              const lr = await fetch("https://raw.githubusercontent.com/kiza57945-sys/tyo/main/bots/majlis-bot.mjs", { signal: AbortSignal.timeout(10_000) });
              if (!lr.ok) throw new Error("lib_missing");
              files.push({ path: "majlis-bot.mjs", data: await lr.text() });
            }
            if (!files.some((f) => f.path === "package.json")) files.push({ path: "package.json", data: JSON.stringify({ name: "zenochat-bot", version: "1.0.0", type: "module", main: "index.mjs", scripts: { start: "node index.mjs" } }, null, 2) });
            if (!files.some((f) => /^readme/i.test(f.path))) files.push({ path: "README.txt", data: BOT_README });
          }
          if (files.length === 1 && !files[0].path.includes("/")) {
            name = files[0].path; data = strToU8(files[0].data); mime = "text/plain";
          } else {
            const z: Record<string, Uint8Array> = {};
            for (const f of files) z[f.path] = strToU8(f.data);
            data = zipSync(z); name = isBot ? "zenochat-bot.zip" : "zeno-project.zip"; mime = "application/zip";
          }
          if (data.length > 5_000_000) throw new Error("too_big");
          const path = `${msg.conversation_id}/zeno-${Date.now()}.${mime === "application/zip" ? "zip" : "txt"}`;
          const up = await admin.storage.from("chat-media").upload(path, data, { contentType: mime });
          if (up.error) throw up.error;
          if (rest) await say(rest);
          await admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zeno.id, body: name.slice(0, 150), kind: "file", media_path: path });
        } else {
          let out = rest || raw;
          let think = "";
          const tm = out.match(/<<<THINK>>>([\s\S]*?)(?:<<<ENDTHINK>>>|$)/);
          if (tm) { think = tm[1].trim(); out = out.replace(tm[0], "").trim(); }
          out = out.replace(/<<<ENDTHINK>>>/g, "").trim() || raw;
          if (hits.length) out = out.slice(0, 3300) + "\n\n🔎 المصادر:\n" + hits.slice(0, 3).map((h, i) => `${i + 1}. ${h.url}`).join("\n");
          if (think) out = out.slice(0, 3000) + "\n\n[[think]]" + think.slice(0, 700) + "[[/think]]";
          await say(out);
        }
      } else if (mode === "pin") {
        const pins = await pinSearch(prompt, 4);
        if (!pins.length) { await say("ما لقيت نتائج في بينترست الآن 😕 جرّب كلمات أخرى."); }
        else {
          let sent = 0; let vids = 0;
          for (const p of pins) {
            if (sent >= 4) break;
            const b = await fetchBytes(p.img, 4_500_000);
            if (!b) continue;
            const path = `${msg.conversation_id}/zeno-pin-${Date.now()}-${sent}.jpg`;
            const up = await admin.storage.from("chat-media").upload(path, b, { contentType: "image/jpeg" });
            if (up.error) continue;
            await admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zeno.id, body: (p.title || prompt).slice(0, 200), kind: "image", media_path: path });
            sent++;
            if (p.video && vids < 2) {
              const vb = await fetchBytes(p.video, 8_000_000);
              if (vb) {
                const vp = `${msg.conversation_id}/zeno-pin-${Date.now()}-v${vids}.mp4`;
                const vu = await admin.storage.from("chat-media").upload(vp, vb, { contentType: "video/mp4" });
                if (!vu.error) { await admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zeno.id, body: `pinterest-${vids + 1}.mp4`, kind: "file", media_path: vp }); vids++; }
              }
            }
          }
          if (!sent) await say("وجدت نتائج لكن تعذّر تنزيل الصور الآن، أعد المحاولة 🙏");
          else await say(`🔎 من بينترست: ${sent} صور${vids ? ` و${vids} فيديو (ملف قابل للتنزيل)` : ""} لـ «${prompt}»`);
        }
      } else {
        const caption = prompt;
        if (Deno.env.get("GROQ_API_KEY") || Deno.env.get("GEMINI_API_KEY") || Deno.env.get("OPENROUTER_API_KEY")) {
          try {
            prompt = (await textAI([
              { role: "system", content: "Rewrite the user's image idea as one vivid, detailed English prompt for an image generator (subject, style, lighting, composition). Output only the prompt, max 60 words." },
              { role: "user", content: prompt }])).slice(0, 500);
          } catch (_) { /* keep original */ }
        }
        const full = mode === "sticker"
          ? `${prompt}, cute die-cut sticker, thick white outline, flat vector illustration, plain background`
          : prompt;
        const img = await imageAI(full);
        const path = `${msg.conversation_id}/zeno-${Date.now()}.jpg`;
        const up = await admin.storage.from("chat-media").upload(path, img, { contentType: "image/jpeg" });
        if (up.error) throw up.error;
        await admin.from("messages").insert({ conversation_id: msg.conversation_id, sender_id: zeno.id, body: caption.slice(0, 200), kind: mode === "sticker" ? "sticker" : "image", media_path: path });
      }
    } catch (e) {
      console.error("zeno failed", String(e));
      await say(String(e).includes("rate_limited")
        ? "الخدمة المجانية مزدحمة الآن، أعد المحاولة بعد دقيقة 🙏"
        : "تعذّر تنفيذ الطلب الآن، جرّب مرة أخرى بعد قليل 🙏");
    }
    return json({ ok: true });
  } catch (e) {
    console.error(e);
    return json({ error: "server" }, 500);
  }
});
