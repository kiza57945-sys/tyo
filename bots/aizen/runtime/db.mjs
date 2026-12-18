// قاعدة بيانات JSON بسيطة: كل تعديل (حتى المتداخل) يُحفظ تلقائياً بكتابة آمنة.
// تعمل مثل global.db القديمة: db.users[id] = {...} ثم تعديل الحقول مباشرة.
import fs from "node:fs";
import path from "node:path";

const RAW = Symbol("raw");

export function createDB(file) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const read = (f) => {
    try {
      const raw = fs.readFileSync(f, "utf8");
      const d = raw.trim() ? JSON.parse(raw) : null;
      return d && typeof d === "object" ? d : null;
    } catch { return null; }
  };
  const data = read(file) ?? read(file + ".bak") ?? {};
  data.users ??= {};
  data.groups ??= {};

  let timer = null;
  let lastBackup = 0;
  const flush = () => {
    if (timer) { clearTimeout(timer); timer = null; }
    try {
      const tmp = file + ".tmp";
      fs.writeFileSync(tmp, JSON.stringify(data));
      if (fs.existsSync(file) && Date.now() - lastBackup > 300_000) {
        fs.copyFileSync(file, file + ".bak");
        lastBackup = Date.now();
      }
      fs.renameSync(tmp, file);
    } catch (e) { console.error("[db] فشل الحفظ:", e.message); }
  };
  const save = () => {
    if (timer) return;
    timer = setTimeout(flush, 400);
    timer.unref?.();
  };

  const cache = new WeakMap();
  const wrap = (obj) => {
    if (cache.has(obj)) return cache.get(obj);
    const p = new Proxy(obj, {
      get(t, k, r) {
        if (k === RAW) return t;
        const v = Reflect.get(t, k, r);
        return v && typeof v === "object" ? wrap(v) : v;
      },
      set(t, k, v, r) { const ok = Reflect.set(t, k, v && v[RAW] ? v[RAW] : v, r); save(); return ok; },
      deleteProperty(t, k) { const ok = Reflect.deleteProperty(t, k); save(); return ok; },
    });
    cache.set(obj, p);
    return p;
  };
  process.on("exit", flush);
  return { db: wrap(data), flush, raw: data };
}
