// يشغّل إضافات ايزن (المجمَّعة وقت البناء) داخل الدالة السحابية، بحالة محفوظة في bot_state.
import { AizenAdapter } from "../../bots/aizen-adapter/adapter.mjs";
import { _load, _dump } from "./shims/vfs.js";
import UltraDB, { flushDB } from "aizen:db";
import plugins from "aizen:plugins";

const MAX_STATE = 900_000;

// rest: دالة REST تُمرَّر من الدالة الأم، فلا يصل مفتاح الخدمة إلى كود الإضافات أبداً
export async function runAizen({ rest, botId, botUsername, ownerUsername, conversationId, message, sender }) {
  const st = await rest(`/rest/v1/bot_state?bot_id=eq.${botId}&select=data`);
  const before = st.data?.[0]?.data?.files ?? {};
  _load(before);
  globalThis.db = new UltraDB();
  const bot = {
    me: { id: botId }, username: botUsername,
    api: rest,
    async send(conv, text) {
      const r = await rest("/rest/v1/messages", { method: "POST", body: { conversation_id: conv, sender_id: botId, body: String(text).slice(0, 3800), kind: "text" } });
      if (!r.ok) throw new Error("send failed " + r.status);
    },
    async conversation(id) {
      const r = await rest(`/rest/v1/conversations?id=eq.${id}&select=id,is_group,name`);
      return r.data?.[0] ?? { id, is_group: false, name: null };
    },
    async resolveUsernames(names) {
      const list = [...new Set(names.map((x) => x.toLowerCase()))].filter((n) => /^[a-z0-9_]{3,20}$/.test(n)).map((n) => `"${n}"`).join(",");
      if (!list) return [];
      const r = await rest(`/rest/v1/profiles?username=in.(${list})&select=id,username,display_name,is_bot`);
      return r.data ?? [];
    },
  };
  const ad = new AizenAdapter({ bot, dir: ".", owners: ownerUsername ? [ownerUsername] : [] });
  for (const [file, h] of plugins) ad.addPlugin(file, h);
  globalThis._mainOwners = ownerUsername ? [] : [];
  await ad.handle({
    message, text: message.body, conversationId,
    sender: { id: sender.id, username: sender.username, name: sender.display_name },
    reply: () => {},
  });
  try { flushDB(); } catch { /* لا شيء */ }
  const after = _dump();
  const a = JSON.stringify(after);
  if (a !== JSON.stringify(before) && a.length < MAX_STATE) {
    await rest("/rest/v1/bot_state?on_conflict=bot_id", {
      method: "POST", headers: { Prefer: "resolution=merge-duplicates,return=minimal" },
      body: { bot_id: botId, data: { files: after }, updated_at: new Date().toISOString() },
    });
  }
}
