// App Store Connect API の呼び出し。鍵は GitHub の Secrets から環境変数で渡す。
import { createSign, createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import path from "node:path";
const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss, ASC_KEY_PATH: keyPath } = process.env;
function token() {
  const b64 = o => Buffer.from(JSON.stringify(o)).toString("base64url"), now = Math.floor(Date.now() / 1000);
  const d = `${b64({ alg: "ES256", kid, typ: "JWT" })}.${b64({ iss, iat: now, exp: now + 1100, aud: "appstoreconnect-v1" })}`;
  return `${d}.${createSign("SHA256").update(d).sign({ key: readFileSync(keyPath, "utf8"), dsaEncoding: "ieee-p1363" }).toString("base64url")}`;
}
let tok, at = 0;
export async function api(method, p, body) {
  if (Date.now() - at > 15 * 60e3) { tok = token(); at = Date.now(); }
  for (let i = 0; i < 5; i++) {
    const r = await fetch(p.startsWith("http") ? p : `https://api.appstoreconnect.apple.com${p}`, { method, headers: { Authorization: `Bearer ${tok}`, "Content-Type": "application/json" }, body: body && JSON.stringify(body) });
    if (r.status === 429 || r.status >= 500) { await new Promise(s => setTimeout(s, 3000 * (i + 1))); continue; }
    const t = await r.text(), j = t ? JSON.parse(t) : {};
    if (!r.ok) { const e = new Error(`${method} ${p.split("?")[0]} ${r.status}: ${(j.errors || []).map(x => `${x.detail || x.title}${x.source?.pointer ? ` (${x.source.pointer})` : ""}`).join(" / ")}`); e.status = r.status; throw e; }
    return j;
  }
  throw new Error(`${method} ${p}: 何度試しても失敗`);
}
export const get = p => api("GET", p), post = (p, type, attributes, relationships, included) => api("POST", p, { data: { type, attributes, relationships }, ...(included && { included }) }),
  patch = (p, type, id, attributes, relationships) => api("PATCH", p, { data: { type, id, attributes, relationships } }), del = p => api("DELETE", p);
export const one = (type, id) => ({ data: { type, id } }), many = (type, ids) => ({ data: ids.map(id => ({ type, id })) });
export let failures = 0;
export async function attempt(label, fn) { try { const r = await fn(); console.log("  ok", label); return r; } catch (e) { failures++; console.log(`::error::${label}: ${e.message}`); return null; } }
export async function upload(kind, relationships, file) {
  const bytes = readFileSync(file), s = (await post(`/v1/${kind}`, kind, { fileName: path.basename(file), fileSize: bytes.length }, relationships)).data;
  for (const op of s.attributes.uploadOperations) {
    const r = await fetch(op.url, { method: op.method, headers: Object.fromEntries((op.requestHeaders || []).map(h => [h.name, h.value])), body: bytes.subarray(op.offset, op.offset + op.length) });
    if (!r.ok) throw new Error(`アップロード ${r.status}`);
  }
  await patch(`/v1/${kind}/${s.id}`, kind, s.id, { uploaded: true, sourceFileChecksum: createHash("md5").update(bytes).digest("hex") });
}
export const EDITABLE = ["PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"];
export const BUNDLE = "com.koshin.metsubou";
export async function theApp() {
  const app = (await get(`/v1/apps?filter[bundleId]=${BUNDLE}`)).data[0], vs = (await get(`/v1/apps/${app.id}/appStoreVersions?filter[platform]=IOS&limit=5`)).data;
  return { app, version: vs.find(v => EDITABLE.includes(v.attributes.appStoreState)), versions: vs };
}
