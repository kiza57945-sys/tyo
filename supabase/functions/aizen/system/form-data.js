// بديل صغير لمكتبة form-data: يجمع الأجزاء ويحوّلها axios الصغير إلى FormData الأصلي.
export default class FormData {
  constructor() { this.parts = []; }
  append(name, value, opts) { this.parts.push([name, value, typeof opts === "string" ? { filename: opts } : (opts ?? {})]); }
  getHeaders() { return {}; }
}
