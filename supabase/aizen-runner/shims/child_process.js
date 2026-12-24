// ممنوع تنفيذ أوامر على الخادم
const no = () => { throw new Error("child_process غير متاح"); };
export const exec = no, execSync = no, spawn = no, spawnSync = no, execFile = no, fork = no;
export default { exec, execSync, spawn, spawnSync, execFile, fork };
