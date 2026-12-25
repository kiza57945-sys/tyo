#!/usr/bin/env python3
"""يحوّل إضافات AIZEN (ESM) إلى وحدات صغيرة قابلة للتنفيذ داخل Supabase Edge، ويكتب bundle.json.
التشغيل:  python3 build_bundle.py   (ثم commit + push؛ الدالة تقرأ الملف من GitHub)"""
import os, re, json, posixpath

BASE = os.path.dirname(os.path.abspath(__file__))
mods = {}

def resolve(frm, spec):
    if spec.startswith("."):
        return posixpath.normpath(posixpath.join(posixpath.dirname(frm), spec))
    return spec

def transform(path, src):
    tail = []
    def imp_named(m):
        names = m.group(1).strip()
        names = re.sub(r"\s+as\s+", ": ", names)
        return f"const {{{names}}} = __r({json.dumps(resolve(path, m.group(2)))});"
    src = re.sub(r"import\s*\{([^}]*)\}\s*from\s*['\"]([^'\"]+)['\"];?", imp_named, src)
    src = re.sub(r"import\s+\*\s+as\s+(\w+)\s+from\s*['\"]([^'\"]+)['\"];?", lambda m: f"const {m.group(1)} = __r({json.dumps(resolve(path, m.group(2)))});", src)
    src = re.sub(r"import\s+(\w+)\s*,\s*\{([^}]*)\}\s*from\s*['\"]([^'\"]+)['\"];?",
                 lambda m: f"const {m.group(1)} = __d(__r({json.dumps(resolve(path, m.group(3)))})); const {{{re.sub(chr(92)+'s+as'+chr(92)+'s+', ': ', m.group(2))}}} = __r({json.dumps(resolve(path, m.group(3)))});", src)
    src = re.sub(r"import\s+(\w+)\s+from\s*['\"]([^'\"]+)['\"];?", lambda m: f"const {m.group(1)} = __d(__r({json.dumps(resolve(path, m.group(2)))}));", src)
    src = re.sub(r"import\(\s*['\"]([^'\"]+)['\"]\s*\)", lambda m: f"Promise.resolve(__r({json.dumps(resolve(path, m.group(1)))}))", src)
    src = re.sub(r"^export\s+default\s+(async\s+function|function|class)\s+(\w+)", lambda m: f"{m.group(1)} {m.group(2)}", src, flags=re.M)
    # أسماء export default function تُسجَّل في النهاية
    dm = re.search(r"^export\s+default\s+(async\s+function|function|class)\s+(\w+)", open(os.path.join(BASE, path), encoding="utf8").read(), flags=re.M)
    if dm: tail.append(f"__e.default = {dm.group(2)};")
    src = re.sub(r"^export\s+default\s+", "__e.default = ", src, flags=re.M)
    for m in re.finditer(r"^export\s+(?:async\s+)?(?:function|const|let|var|class)\s+(\w+)", src, flags=re.M):
        tail.append(f"__e.{m.group(1)} = {m.group(1)};")
    src = re.sub(r"^export\s+(?=(async\s+)?(function|const|let|var|class)\b)", "", src, flags=re.M)
    for m in re.finditer(r"^export\s*\{([^}]*)\};?", src, flags=re.M):
        for n in m.group(1).split(","):
            n = n.strip()
            if n:
                a, _, b = n.partition(" as ")
                tail.append(f"__e.{(b or a).strip()} = {a.strip()};")
    src = re.sub(r"^export\s*\{[^}]*\};?", "", src, flags=re.M)
    return src + "\n" + "\n".join(tail)

for sub in ("plugins", "system"):
    for r, _, fs in os.walk(os.path.join(BASE, sub)):
        for f in fs:
            if f.endswith(".js"):
                p = os.path.relpath(os.path.join(r, f), BASE).replace(os.sep, "/")
                s = open(os.path.join(BASE, p), encoding="utf8").read()
                mods[p] = transform(p, s)

json.dump(mods, open(os.path.join(BASE, "bundle.json"), "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
print(len(mods), "modules,", os.path.getsize(os.path.join(BASE, "bundle.json")) // 1024, "KB")
