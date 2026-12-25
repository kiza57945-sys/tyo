const VIDEOS = [
    'https://files.catbox.moe/m5av3l.mp4',
    'https://files.catbox.moe/ko1adw.mp4'
];

const handler = async (m, { conn }) => {
    try {
        const video = VIDEOS[
            Math.floor(Math.random() * VIDEOS.length)
        ];

        await conn.sendMessage(
            m.chat,
            {
                video: {
                    url: video
                },
                ptv: true
            },
            {
                quoted: m
            }
        );

    } catch (error) {
        console.error('❌ NAGI ERROR:', error);

        await m.reply(
            `❌ حصل خطأ في إرسال الفيديو\n\n` +
            `📄 ${error?.message || error}`
        );
    }
};

handler.before = async (m, { conn }) => {
    if (!m.text) return;

    const text = m.text
        .trim()
        .replace(/\s+/g, '');

    const words = [
        'ناغي',
        'نااغي',
        'ناجي',
        'نااجي'
    ];

    if (!words.includes(text)) return;

    try {
        const video = VIDEOS[
            Math.floor(Math.random() * VIDEOS.length)
        ];

        await conn.sendMessage(
            m.chat,
            {
                video: {
                    url: video
                },
                ptv: true
            },
            {
                quoted: m
            }
        );

    } catch (error) {
        console.error('❌ NAGI BEFORE ERROR:', error);
    }

    return true;
};

handler.command = [
    'أيزن',
    'اايزن',
    'ايزن',
    'آيزن'
];

export default handler;
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
