// ---------------------------------------------------------------- البحث في الإنترنت وقراءة الروابط
export type Hit = { title: string; url: string; snippet: string };
const strip = (s: string) => s.replace(/<[^>]+>/g, "").replace(/&amp;/g, "&").replace(/&quot;/g, '"').replace(/&#x27;|&#39;/g, "'").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/\s+/g, " ").trim();

async function ddg(q: string): Promise<Hit[]> {
  const r = await fetch("https://html.duckduckgo.com/html/?q=" + encodeURIComponent(q), {
    headers: { "User-Agent": "Mozilla/5.0 (compatible; ZenoChat/1.0)", "Accept-Language": "ar,en;q=0.8" }, signal: AbortSignal.timeout(9000),
  });
  if (!r.ok) throw new Error("ddg " + r.status);
  const html = await r.text();
  const out: Hit[] = [];
  const re = /class="result__a"[^>]*href="([^"]+)"[^>]*>([\s\S]*?)<\/a>[\s\S]*?class="result__snippet"[^>]*>([\s\S]*?)<\/a>/g;
  let m: RegExpExecArray | null;
  while ((m = re.exec(html)) && out.length < 5) {
    let u = m[1].replace(/&amp;/g, "&");
    const e = u.match(/[?&]uddg=([^&]+)/);
    if (e) u = decodeURIComponent(e[1]);
    if (u.startsWith("//")) u = "https:" + u;
    if (!/^https?:/.test(u)) continue;
    out.push({ title: strip(m[2]).slice(0, 120), url: u, snippet: strip(m[3]).slice(0, 300) });
  }
  return out;
}

async function wiki(q: string): Promise<Hit[]> {
  const lang = /[\u0600-\u06FF]/.test(q) ? "ar" : "en";
  const r = await fetch(`https://${lang}.wikipedia.org/w/api.php?action=query&list=search&srsearch=${encodeURIComponent(q)}&srlimit=4&format=json&origin=*`, { signal: AbortSignal.timeout(7000) });
  if (!r.ok) throw new Error("wiki " + r.status);
  const j = await r.json();
  return (j?.query?.search ?? []).map((x: any) => ({
    title: String(x.title), url: `https://${lang}.wikipedia.org/wiki/${encodeURIComponent(String(x.title).replace(/ /g, "_"))}`, snippet: strip(String(x.snippet)).slice(0, 300),
  }));
}

export async function pageText(u: string, n = 1800): Promise<string> {
  try {
    const r = await fetch(u, { headers: { "User-Agent": "Mozilla/5.0 (compatible; ZenoChat/1.0)" }, signal: AbortSignal.timeout(7000) });
    if (!r.ok || !(r.headers.get("content-type") ?? "").includes("text/")) return "";
    const h = (await r.text()).slice(0, 400_000).replace(/<(script|style|noscript|svg|nav|footer|header)[\s\S]*?<\/\1>/gi, " ");
    return strip(h).slice(0, n);
  } catch { return ""; }
}

export async function webSearch(q: string): Promise<{ hits: Hit[]; ctx: string }> {
  let hits: Hit[] = [];
  try { hits = await ddg(q); } catch (e) { console.error("ddg failed", String(e)); }
  if (!hits.length) { try { hits = await wiki(q); } catch (e) { console.error("wiki failed", String(e)); } }
  if (!hits.length) return { hits, ctx: "" };
  const top = await pageText(hits[0].url);
  const ctx = hits.map((h, i) => `[${i + 1}] ${h.title} — ${h.url}\n${h.snippet}`).join("\n") + (top ? `\nمقتطف من [1]: ${top}` : "");
  return { hits, ctx };
}

export const SEARCH_CMD = /^\s*(?:@zeno(?:_ai)?\s+)?\/?(search|بحث|ابحث(?:\s+عن)?|web)\s+([\s\S]+)/i;
export const NEEDS_WEB = /(ابحث|دور على|بحث|search|google|جوجل|أخبار|اخبار|آخر|اخر\s|أحدث|احدث|حاليا|حالياً|الآن|الان|اليوم|هذا الأسبوع|هالاسبوع|سعر|اسعار|أسعار|نتيجة مباراة|نتائج|طقس|الطقس|درجة الحرارة|latest|news|price|current|today|score|weather|202[5-9]|من هو رئيس|من هو الرئيس|كم عمر|متى (?:سيصدر|يصدر|موعد))/i;

