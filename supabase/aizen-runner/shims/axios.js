// بديل axios فوق fetch (لا مكتبات خارجية على الخادم). يغطي get/post/request وخيارات الاستعمال الشائعة.
class AxiosError extends Error {
  constructor(msg, response, code) { super(msg); this.name = "AxiosError"; this.response = response; this.code = code; this.isAxiosError = true; }
}
function build(url, cfg) {
  let u = String(cfg.baseURL ? new URL(url, cfg.baseURL) : url);
  if (cfg.params) {
    const q = new URLSearchParams();
    for (const [k, v] of Object.entries(cfg.params)) if (v !== undefined && v !== null) q.append(k, String(v));
    u += (u.includes("?") ? "&" : "?") + q.toString();
  }
  return u;
}
async function request(cfg) {
  const method = (cfg.method ?? "get").toUpperCase();
  const headers = { "User-Agent": "Mozilla/5.0", ...(cfg.headers ?? {}) };
  let body = cfg.data;
  if (body !== undefined && body !== null && typeof body === "object" && !(body instanceof Uint8Array) && !(body instanceof ArrayBuffer) && !(body instanceof URLSearchParams)) {
    if (!Object.keys(headers).some((h) => h.toLowerCase() === "content-type")) headers["Content-Type"] = "application/json";
    body = JSON.stringify(body);
  }
  const ctl = new AbortController();
  const timer = cfg.timeout ? setTimeout(() => ctl.abort(), cfg.timeout) : null;
  let res;
  try {
    res = await fetch(build(cfg.url, cfg), { method, headers, body: method === "GET" || method === "HEAD" ? undefined : body, signal: ctl.signal, redirect: cfg.maxRedirects === 0 ? "manual" : "follow" });
  } catch (e) {
    throw new AxiosError(ctl.signal.aborted ? "timeout of " + cfg.timeout + "ms exceeded" : String(e.message ?? e), undefined, ctl.signal.aborted ? "ECONNABORTED" : "ERR_NETWORK");
  } finally { if (timer) clearTimeout(timer); }
  let data;
  const rt = cfg.responseType;
  if (rt === "arraybuffer") data = Buffer.from(await res.arrayBuffer());
  else if (rt === "stream") throw new AxiosError("stream غير مدعوم على الخادم");
  else {
    const t = await res.text();
    if (rt === "text") data = t; else { try { data = JSON.parse(t); } catch { data = t; } }
  }
  const out = { data, status: res.status, statusText: res.statusText, headers: Object.fromEntries(res.headers), config: cfg, request: {} };
  const ok = (cfg.validateStatus ?? ((s) => s >= 200 && s < 300))(res.status);
  if (!ok) throw new AxiosError("Request failed with status code " + res.status, out);
  return out;
}
function make(defaults = {}) {
  const f = (a, b) => request({ ...defaults, ...(typeof a === "string" ? { url: a } : {}), ...(typeof a === "string" ? b : a) });
  f.request = (c) => request({ ...defaults, ...c });
  for (const m of ["get", "delete", "head", "options"]) f[m] = (url, c = {}) => request({ ...defaults, ...c, url, method: m });
  for (const m of ["post", "put", "patch"]) f[m] = (url, data, c = {}) => request({ ...defaults, ...c, url, data, method: m });
  f.create = (d = {}) => make({ ...defaults, ...d });
  f.defaults = { headers: { common: {} } };
  f.isAxiosError = (e) => !!e?.isAxiosError;
  f.AxiosError = AxiosError;
  return f;
}
const axios = make();
export default axios;
export { AxiosError };
