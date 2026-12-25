// أمر المطور: يعرض كارت جهة اتصال المطور
// بيستخدم قايمة owners من index.js (مفيش أرقام ثابتة هنا)

const cleanNum = (v) => String(v || '').split('@')[0].split(':')[0].replace(/\D/g, '');

let handler = async (m, { conn, bot, text }) => {
    const owners = (bot?.config?.owners || global._mainOwners || [])
        .filter(o => cleanNum(o?.jid));

    if (!owners.length) return m.reply('*❌ مفيش مطور متسجل*');

    let arg = String(text || '').trim().toLowerCase();
    if (!arg && m.body) {
        const parts = String(m.body).trim().split(/\s+/);
        if (parts.length > 1) arg = parts.slice(1).join(' ').toLowerCase();
    }

    let dev = owners[0];
    if (arg) {
        dev = owners.find(o => String(o.name || '').toLowerCase() === arg || cleanNum(o.jid) === arg.replace(/\D/g, ''));
        if (!dev) {
            const list = [...new Set(owners.map(o => o.name || cleanNum(o.jid)))].join('\n');
            return m.reply(`*❌ مطور غير معروف*\n\n*الأسماء المتاحة:*\n${list}`);
        }
    }

    const num = cleanNum(dev.jid);
    const watermark = dev.name || num;

    const quoted = {
        key: { fromMe: false, participant: '0@s.whatsapp.net', remoteJid: 'status@broadcast' },
        message: { conversation: 'AIZEN BOT' }
    };

    const vcard = `BEGIN:VCARD\nVERSION:3.0\nFN:${watermark}\nTEL;type=CELL;waid=${num}:+${num}\nEND:VCARD`;
    const img = 'https://i.postimg.cc/JntTcfnP/782d05642e3887d29ed37900aa767c6a.jpg';

    await conn.sendMessage(m.chat, {
        contacts: { displayName: watermark, contacts: [{ vcard }] },
        contextInfo: {
            forwardingScore: 2023,
            externalAdReply: {
                title: 'AIZEN BOT | Developer',
                body: watermark,
                sourceUrl: `https://wa.me/${num}`,
                thumbnailUrl: img,
                mediaType: 1,
                showAdAttribution: true,
                renderLargerThumbnail: true
            }
        }
    }, { quoted });
};

handler.command = /^(owner|مطور|المطور)$/i;

export default handler;
