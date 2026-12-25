import axios from "../../system/axios.js";

// أمر برة: توليد صورة بالذكاء الاصطناعي (Pollinations) — تغيير بروفايل البوت للمطور فقط
async function generate(prompt) {
    const seed = Math.floor(Math.random() * 99999);
    const url = `https://image.pollinations.ai/prompt/${encodeURIComponent(prompt)}?model=flux&width=1024&height=1024&seed=${seed}&nologo=true`;
    const res = await axios.get(url, {
        responseType: 'arraybuffer',
        timeout: 120000,
        headers: { 'User-Agent': 'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36' }
    });
    return Buffer.from(res.data);
}

const handler = async (m, { conn, text }) => {
    if (!text) {
        return m.reply(`⚠️ *استخدام خاطئ*
╔══『 📝 المثال 』══╗
║.برة ولد لابس جلبة مغربية
║.برة اسد في صحراء طنجة
╚══════════════╝`);
    }

    const desc = text.trim();
    await m.reply(`🎨 *جاري التوليد...*\nالوصف: ${desc}`);

    try {
        const img = await generate(`high quality, ${desc}, detailed, 4k`);
        if (!img?.length) return m.reply('❌ فشل التوليد');

        await conn.sendMessage(m.chat, {
            image: img,
            caption: `╔══『 🖼️ برة 』══╗
║
║ 📝 الوصف: ${desc}
║ 👤 الطلب: @${m.sender.split('@')[0]}
║
╚══════════╝
> © AIZEN BOT`,
            mentions: [m.sender]
        }, { quoted: m });

        // تغيير بروفايل البوت: للمطور فقط (قبل كده أي حد كان يقدر يغيّره)
        if (m.isOwner) {
            try {
                await conn.updateProfilePicture(conn.user.id, img);
                await conn.sendMessage(m.chat, { text: `✅ *تم تغيير بروفايل البوت*\nالصورة الجديدة: ${desc} 👑` });
            } catch {
                await conn.sendMessage(m.chat, { text: '⚠️ الصورة اتولدت بس مقدرتش اغير البروفايل\nاستنى 10 دقايق وحاول تاني' });
            }
        }
    } catch (err) {
        console.error('[bara]', err?.message || err);
        m.reply('❌ حصل خطأ في التوليد، جرب تاني بعد شوية');
    }
};

handler.command  = ['برة', 'بره', 'bara'];
handler.usage    = ['برة <الوصف>'];
handler.category = 'ai';
export default handler;
