// دوال مساعدة تستدعيها الإضافات (نسخة خفيفة تعمل داخل Supabase Edge).

/** يسأل الذكاء الاصطناعي ويرجع الرد نصاً (Nezuko أولاً ثم pollinations احتياطاً). */
export async function AiChat({ text, model = "openai", system } = {}) {
  const q = String(text ?? "").slice(0, 1500);
  try {
    const r = await fetch("https://api.nezuko-wa.web.id/api/ai/chat", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ system: system ? String(system).slice(0, 1500) : undefined, messages: [{ role: "user", content: q }], temperature: 0.7, max_tokens: 700 }),
      signal: AbortSignal.timeout(25_000),
    });
    if (r.ok) { const j = await r.json(); if (j?.reply) return String(j.reply).trim(); }
  } catch { /* نجرّب الاحتياطي */ }
  const sys = system ? `&system=${encodeURIComponent(String(system).slice(0, 1500))}` : "";
  const res = await fetch(`https://text.pollinations.ai/${encodeURIComponent(q)}?model=${encodeURIComponent(model)}${sys}`, { signal: AbortSignal.timeout(40_000) });
  if (!res.ok) throw new Error(`خدمة الذكاء الاصطناعي ردّت ${res.status}`);
  return (await res.text()).trim();
}

function sniff(b) {
  if (b[0] === 0x89 && b[1] === 0x50) return ["png", "image/png"];
  if (b[0] === 0xff && b[1] === 0xd8) return ["jpg", "image/jpeg"];
  if (b[0] === 0x47 && b[1] === 0x49) return ["gif", "image/gif"];
  if (b[0] === 0x52 && b[1] === 0x49) return ["webp", "image/webp"];
  if (b[0] === 0x49 && b[1] === 0x44) return ["mp3", "audio/mpeg"];
  return ["bin", "application/octet-stream"];
}

/** يرفع ملفاً إلى catbox.moe ويرجع الرابط. */
export async function uploadToCatbox(buffer) {
  const bytes = new Uint8Array(buffer);
  const [ext, mime] = sniff(bytes);
  const fd = new FormData();
  fd.append("reqtype", "fileupload");
  fd.append("fileToUpload", new Blob([bytes], { type: mime }), `${Date.now()}.${ext}`);
  const r = await fetch("https://catbox.moe/user/api.php", { method: "POST", body: fd, signal: AbortSignal.timeout(40_000) });
  const t = (await r.text()).trim();
  if (!t.includes("catbox")) throw new Error("فشل الرفع");
  return t;
}

/** qu.ax غير مضمون؛ نستخدم catbox بديلاً. */
export const uploadToQuax = uploadToCatbox;

export default { AiChat, uploadToCatbox, uploadToQuax };
