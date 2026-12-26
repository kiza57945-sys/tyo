// بحث Pinterest بلا مفتاح: واجهة JSON الداخلية أولاً ثم استخراج الروابط من صفحة البحث
export type Pin = { img: string; video?: string; title: string };
const UA = "Mozilla/5.0 (Linux; Android 14; Moto E15) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36";

export async function pinSearch(q: string, want = 4): Promise<Pin[]> {
  const out: Pin[] = [];
  try {
    const data = JSON.stringify({ options: { isPrefetch: false, query: q, scope: "pins", no_fetch_context_on_resource: false }, context: {} });
    const u = "https://www.pinterest.com/resource/BaseSearchResource/get/?source_url=" + encodeURIComponent("/search/pins/?q=" + q) + "&data=" + encodeURIComponent(data) + "&_=" + Date.now();
    const r = await fetch(u, { headers: { "User-Agent": UA, "Accept": "application/json, text/javascript, */*; q=0.01", "X-Requested-With": "XMLHttpRequest", "X-Pinterest-AppState": "active", "Accept-Language": "en-US,en;q=0.9" }, signal: AbortSignal.timeout(12_000) });
    if (r.ok) {
      const j = await r.json();
      for (const p of j?.resource_response?.data?.results ?? []) {
        const img = p?.images?.orig?.url ?? p?.images?.["736x"]?.url;
        if (!img) continue;
        const vl = p?.videos?.video_list ?? {};
        const video = (vl.V_720P ?? vl.V_480P ?? vl.V_360P ?? vl.V_HLSV4)?.url;
        out.push({ img, video: video && String(video).endsWith(".mp4") ? video : undefined, title: String(p?.grid_title || p?.title || "").slice(0, 80) });
        if (out.length >= want * 2) break;
      }
    }
  } catch (e) { console.error("pin json", String(e)); }
  if (out.length < want) {
    try {
      const r = await fetch("https://www.pinterest.com/search/pins/?q=" + encodeURIComponent(q), { headers: { "User-Agent": UA, "Accept-Language": "en-US,en;q=0.9" }, signal: AbortSignal.timeout(12_000) });
      const h = await r.text();
      const seen = new Set(out.map((p) => p.img));
      for (const m of h.matchAll(/https:\/\/i\.pinimg\.com\/(?:236x|474x|564x|736x|originals)\/[0-9a-f\/]+\.(?:jpg|png|webp)/g)) {
        const u = m[0].replace(/\/(236x|474x|564x)\//, "/736x/");
        if (seen.has(u)) continue;
        seen.add(u); out.push({ img: u, title: "" });
        if (out.length >= want * 2) break;
      }
    } catch (e) { console.error("pin html", String(e)); }
  }
  return out;
}

export async function fetchBytes(u: string, max = 8_000_000): Promise<Uint8Array | null> {
  try {
    const r = await fetch(u, { headers: { "User-Agent": UA, "Referer": "https://www.pinterest.com/" }, signal: AbortSignal.timeout(25_000) });
    if (!r.ok) return null;
    const b = new Uint8Array(await r.arrayBuffer());
    return b.length > 1000 && b.length <= max ? b : null;
  } catch (_) { return null; }
}
