// بديل صغير لمكتبة axios فوق fetch المدمجة في Node (get وpost فقط)، لتفادي تثبيت مكتبات خارجية.
async function request(method, url, body, opts = {}) {
  const u = new URL(url);
  for (const [k, v] of Object.entries(opts.params ?? {})) u.searchParams.set(k, String(v));
  const headers = { ...(opts.headers ?? {}) };
  let payload = body;
  if (body && Array.isArray(body.parts) && typeof body.getHeaders === "function") {
    const fd = new FormData();
    for (const [n, v, o] of body.parts) {
      if (v && v.__buf) fd.append(n, new Blob([v.__buf], { type: o?.contentType ?? "application/octet-stream" }), o?.filename ?? v.__name ?? "file");
      else if (v instanceof Uint8Array) fd.append(n, new Blob([v], { type: o?.contentType ?? "application/octet-stream" }), o?.filename ?? "file");
      else fd.append(n, String(v));
    }
    payload = fd;
    for (const k of Object.keys(headers)) if (k.toLowerCase() === "content-type") delete headers[k];
  } else if (body && typeof body === "object" && !(body instanceof URLSearchParams)) {
    payload = JSON.stringify(body);
    headers["Content-Type"] ??= "application/json";
  }
  const res = await fetch(u, { method, headers, body: payload, signal: AbortSignal.timeout(opts.timeout ?? 20_000) });
  if (opts.responseType === "arraybuffer" || opts.responseType === "stream") {
    const data = (globalThis.Buffer ?? Uint8Array).from(new Uint8Array(await res.arrayBuffer()));
    if (!res.ok) { const err = new Error(`HTTP ${res.status}`); err.response = { status: res.status, data }; throw err; }
    return { data, status: res.status, headers: Object.fromEntries(res.headers) };
  }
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
