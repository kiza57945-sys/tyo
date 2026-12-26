export type Msg = { role: string; content: string };
const API_KEY = Deno.env.get("ZENO_API_KEY");
const authHeaders = (): Record<string, string> => (API_KEY ? { Authorization: `Bearer ${API_KEY}` } : {});
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

async function chatCompat(base: string, key: string | undefined, model: string, messages: Msg[], maxTokens: number): Promise<string> {
  const r = await fetch(base + "/chat/completions", {
    method: "POST", headers: { "Content-Type": "application/json", ...(key ? { Authorization: `Bearer ${key}` } : {}) },
    body: JSON.stringify({ model, messages, max_tokens: maxTokens, temperature: 0.7 }), signal: AbortSignal.timeout(55_000),
  });
  if (r.status === 402 || r.status === 429) throw new Error("rate_limited");
  if (!r.ok) throw new Error(`text ${r.status} ${base}`);
  const t = (await r.json())?.choices?.[0]?.message?.content;
  if (!t) throw new Error("empty");
  return String(t).trim();
}

export async function textAI(messages: Msg[], maxTokens = 1000): Promise<string> {
  const chain: (() => Promise<string>)[] = [];
  const g = Deno.env.get("GROQ_API_KEY");
  if (g) chain.push(() => chatCompat("https://api.groq.com/openai/v1", g, Deno.env.get("GROQ_MODEL") ?? "llama-3.3-70b-versatile", messages, maxTokens));
  const gm = Deno.env.get("GEMINI_API_KEY");
  if (gm) chain.push(() => chatCompat("https://generativelanguage.googleapis.com/v1beta/openai", gm, Deno.env.get("GEMINI_MODEL") ?? "gemini-2.5-flash", messages, maxTokens));
  const or = Deno.env.get("OPENROUTER_API_KEY");
  if (or) chain.push(() => chatCompat("https://openrouter.ai/api/v1", or, Deno.env.get("OPENROUTER_MODEL") ?? "openrouter/free", messages, maxTokens));
  chain.push(async () => {
    for (let attempt = 0; attempt < 2; attempt++) {
      try { return await chatCompat("https://text.pollinations.ai/openai", API_KEY, "openai-fast", messages, maxTokens); }
      catch (e) { if (String(e).includes("rate_limited") && attempt < 1) { await sleep(46_000); continue; } throw e; }
    }
    throw new Error("rate_limited");
  });
  let last: unknown = new Error("none");
  for (const f of chain) { try { return await f(); } catch (e) { console.error("provider failed", String(e)); last = e; } }
  throw last;
}

export async function imageAI(prompt: string): Promise<Uint8Array> {
  const seed = Math.floor(Math.random() * 1e9);
  const u = `https://image.pollinations.ai/prompt/${encodeURIComponent(prompt.slice(0, 600))}?width=768&height=768&nologo=true&seed=${seed}`;
  const r = await fetch(u, { headers: authHeaders(), signal: AbortSignal.timeout(110_000) });
  if (!r.ok) throw new Error("image " + r.status);
  const ct = r.headers.get("content-type") ?? "";
  if (!ct.startsWith("image/")) throw new Error("not image");
  const b = new Uint8Array(await r.arrayBuffer());
  if (b.length < 2000 || b.length > 4_500_000) throw new Error("bad size");
  return b;
}

