// نظام ملفات افتراضي: إضافات ايزن تحفظ بياناتها في ملفات JSON، والدوال السحابية لا تكتب على القرص،
// فنحفظ الملفات المكتوبة في الذاكرة ونرفعها كلها إلى جدول bot_state بعد كل أمر.
import * as real from "node:fs";
const files = new Map();
const key = (p) => String(p instanceof URL ? p.pathname : p).replace(/\\/g, "/").split("/").filter(Boolean).pop() ?? "";
const enoent = (p) => Object.assign(new Error(`ENOENT: no such file, '${p}'`), { code: "ENOENT" });
export function _load(obj) { files.clear(); for (const [k, v] of Object.entries(obj ?? {})) files.set(k, String(v)); }
export function _dump() { return Object.fromEntries(files); }
export const existsSync = (p) => files.has(key(p)) || (() => { try { return real.existsSync(p); } catch { return false; } })();
export const readFileSync = (p, enc) => {
  if (files.has(key(p))) { const s = files.get(key(p)); return enc ? s : Buffer.from(s); }
  return real.readFileSync(p, enc);
};
export const writeFileSync = (p, d) => { files.set(key(p), typeof d === "string" ? d : Buffer.from(d).toString("utf8")); };
export const appendFileSync = (p, d) => { files.set(key(p), (files.get(key(p)) ?? "") + String(d)); };
export const mkdirSync = () => undefined;
export const renameSync = (a, b) => { if (!files.has(key(a))) throw enoent(a); files.set(key(b), files.get(key(a))); files.delete(key(a)); };
export const copyFileSync = (a, b) => { if (!files.has(key(a))) throw enoent(a); files.set(key(b), files.get(key(a))); };
export const unlinkSync = (p) => { files.delete(key(p)); };
export const rmSync = (p) => { files.delete(key(p)); };
export const readdirSync = () => [];
export const statSync = (p) => { if (!files.has(key(p))) { try { return real.statSync(p); } catch { throw enoent(p); } } const s = files.get(key(p)); return { size: s.length, isFile: () => true, isDirectory: () => false, mtimeMs: Date.now(), mtime: new Date() }; };
export const watch = () => ({ close() {} });
export const watchFile = () => {};
export const promises = {
  readFile: async (p, e) => readFileSync(p, e),
  writeFile: async (p, d) => writeFileSync(p, d),
  appendFile: async (p, d) => appendFileSync(p, d),
  mkdir: async () => undefined,
  unlink: async (p) => unlinkSync(p),
  rm: async (p) => unlinkSync(p),
  readdir: async () => [],
  stat: async (p) => statSync(p),
  access: async (p) => { if (!existsSync(p)) throw enoent(p); },
};
export default { existsSync, readFileSync, writeFileSync, appendFileSync, mkdirSync, renameSync, copyFileSync, unlinkSync, rmSync, readdirSync, statSync, watch, watchFile, promises };
