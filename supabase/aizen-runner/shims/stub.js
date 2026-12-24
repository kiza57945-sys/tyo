// وحدات ثقيلة/خاصة بواتساب غير متاحة على الخادم: تُستورد بلا خطأ وتفشل عند الاستعمال فقط
const no = () => { throw new Error("هذه الميزة غير متاحة على الخادم"); };
export class Sticker { constructor() { no(); } }
export const generateWAMessageFromContent = no;
export default no;
export const fileTypeFromBuffer = no;
