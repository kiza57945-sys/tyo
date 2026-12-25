// plugins/معرف-الجروب.js

let handler = async (m, { conn }) => {
  if (!m.isGroup) {
    return m.reply("❌ استخدم الأمر داخل الجروب المطلوب.");
  }

  return m.reply(
    "✅ معرف الجروب:\n" + m.chat
  );
};

handler.command = ["معرف"];
handler.group = true;

export default handler;
