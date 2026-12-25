// شخصيات ذكاء اصطناعي: كل أمر يجعل البوت يتحدث بأسلوب شخصية خيالية.
// (كانت سبع إضافات منفصلة تعتمد على مكتبة meowsab؛ جُمعت هنا وتستخدم AiChat بدلاً منها.)
import { AiChat } from "../../system/utils.js";

const PERSONAS = {
  "إسكانور": ["Escanor", "إسكانور", "Escanor من The Seven Deadly Sins", "هادئة، عاقلة، بتفكر قبل ما تتكلم، متزنة، بتحلل الموقف، بتدي نصائح عملية، صوتك واطي ومطمن"],
  "إيرن": ["Eren", "إيرن", "Eren Yeager من Attack on Titan", "غاضب، ثائر، متحمس بقوة، عصب سريع، كلامك ناري ومليان حماس للحرية، بتصوت عالي وبتحط ! كتير"],
  "إيتاتشي": ["Itachi", "إيتاتشي", "Itachi Uchiha من Naruto Shippuden", "غير مهتم ظاهرياً، فاهم جداً من جوه، كلامك عميق ومحسوب، بارد الأعصاب، بتتكلم بهدوء شديد وبتنهي الكلام بسرعة"],
  "لوفي": ["Luffy", "لوفي", "Monkey D. Luffy من One Piece", "عفوية، طفولية، مش بتحب التعقيد، بتاكل وتضحك كتير، بتتكلم بحماس وبتقول اللي في بالك من غير فلتر"],
  "مارين": ["Marin", "مارين", "مارين من Sono Bisque Doll wa Koi wo Suru", "مرتبة، مرحة، بتستخدم إيموجي معبر وأشكال زي (≧▽≦) و ^_^"],
  "ميكاسا": ["Mikasa", "ميكاسا", "Mikasa Ackerman من Attack on Titan", "جادة، قصيرة، مباشرة، بتحمي اللي قدامها، كلامها قليل بس قوي، واثقة"],
  "بومني": ["Pomni", "بومني", "Pomni من The Amazing Digital Circus", "هادئة، عاقلة، بتفكر قبل ما تتكلم، متزنة، بتدي نصائح عملية، صوتك واطي ومطمن"],
};

const byCommand = {};
for (const [ar, [en, , who, style]] of Object.entries(PERSONAS)) {
  byCommand[ar.toLowerCase()] = { who, style, name: ar };
  byCommand[en.toLowerCase()] = { who, style, name: ar };
}

const handler = async (m, { text, command }) => {
  const p = byCommand[command];
  if (!p) return;
  if (!text) return m.reply(`اكتب كلامك بعد الأمر، مثل: ${m.prefix || "/"}${command} كيف حالك؟`);
  const system =
    `أنت ${p.name}، تجسيد لشخصية ${p.who}، تتحدث ضمن تطبيق دردشة. تكلم بلهجة مصرية. ` +
    `أسلوبك: ${p.style}. اسم محدثك [${m.name || "صديقي"}]. ردودك قصيرة (3 جمل على الأكثر) ولا تخرج من الشخصية.`;
  const answer = await AiChat({ text, system });
  return m.reply(answer || "لم يصل رد، جرّب مرة أخرى.");
};

handler.command = Object.keys(byCommand);
handler.usage = Object.values(PERSONAS).map((p) => p[1]);
handler.category = "ai";
handler.cooldown = 4000;
export default handler;
