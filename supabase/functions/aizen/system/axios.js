// بديل صغير لمكتبة axios فوق fetch المدمجة في Node (get وpost فقط)، لتفادي تثبيت مكتبات خارجية.
async function request(method, url, body, opts = {}) {
  const u = new URL(url);
  for (const [k, v] of Object.entries(opts.params ?? {})) u.searchParams.set(k, String(v));
  const headers = { ...(opts.headers ?? {}) };
  let payload = body;
  if (body && typeof body === "object" && !(body instanceof URLSearchParams)) {
    payload = JSON.stringify(body);
    headers["Content-Type"] ??= "application/json";
  }
  const res = await fetch(u, { method, headers, body: payload, signal: AbortSignal.timeout(opts.timeout ?? 20_000) });
  const text = await res.text();
  let data = text;
  if ((res.headers.get("content-type") ?? "").includes("json")) { try { data = JSON.parse(text); } catch { /* نص */ } }
  if (!res.ok) {
    const err = new Error(`HTTP ${res.status}`);
    err.response = { status: res.status, data };
    throw err;
  }
  return { data, status: res.status, headers: Object.fromEntries(res.headers) };
}
const axios = {
  get: (url, opts) => request("GET", url, undefined, opts),
  post: (url, body, opts) => request("POST", url, body, opts),
};
export default axios;
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
// --------------------------------------------------------------------------------
