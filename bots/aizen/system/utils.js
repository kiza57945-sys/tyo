// دوال مساعدة تستدعيها الإضافات. (النسخة الأصلية كانت تحمّل مكتبات ملصقات وصور وتشغّل ffmpeg؛ لا حاجة لها هنا.)

/** يسأل نموذج ذكاء اصطناعي مجاني عبر pollinations.ai ويرجع الرد نصاً.
 *  تنبيه: النص المرسل يذهب إلى خدمة خارجية. */
export async function AiChat({ text, model = "openai", system } = {}) {
  const q = encodeURIComponent(String(text ?? "").slice(0, 1500));
  const sys = system ? `&system=${encodeURIComponent(String(system).slice(0, 1500))}` : "";
  const res = await fetch(`https://text.pollinations.ai/${q}?model=${encodeURIComponent(model)}${sys}`, {
    signal: AbortSignal.timeout(45_000),
  });
  if (!res.ok) throw new Error(`خدمة الذكاء الاصطناعي ردّت ${res.status}`);
  return (await res.text()).trim();
}

export default { AiChat };
