// 本番の共同の島に、アプリと同じ通信をして確かめる(SharedIslands.swift と同じ形)。約1分半かかる。
// 作った匿名の登録は最後に消す。島は規則で消せないので、空の島が1つ残る。
const K = process.env.FIREBASE_API_KEY, P = "metsubou", ROOT = `projects/${P}/databases/(default)/documents`, FS = "https://firestore.googleapis.com/v1/";
if (!K) { console.log("::error::FIREBASE_API_KEY が Secrets にない"); process.exit(1); }
const send = async (url, body, token) => {
  const r = await fetch(url, { method: body ? "POST" : "GET", headers: { "Content-Type": "application/json", "X-Ios-Bundle-Identifier": "com.koshin.metsubou", ...(token && { Authorization: `Bearer ${token}` }) }, body: body && JSON.stringify(body) });
  const j = await r.json().catch(() => ({})); return { ok: r.ok, status: r.status, j, why: `${r.status} ${j.error?.status ?? ""} ${(j.error?.message ?? "").replaceAll(K, "***").slice(0, 160)}` };
};
let bad = 0; const ok = (n, c, why = "") => { if (!c) bad++; console.log(c ? `OK ${n}` : `::error::${n} ${why}`); };
const int = v => ({ integerValue: String(v) }), str = v => ({ stringValue: v }), map = f => ({ mapValue: { fields: f } }), member = (n, m = 0, e = 0, d = 0, t = 0) => map({ n: int(n), m: int(m), e: int(e), d: int(d), t: int(t) });
const signIn = async () => { const r = await send(`https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=${K}`, { returnSecureToken: true }); if (!r.ok) { ok("匿名ログイン", false, r.why); process.exit(1); } return { uid: r.j.localId, token: r.j.idToken, refresh: r.j.refreshToken }; };
const code = String(Math.floor(Math.random() * 1e8)).padStart(8, "0");
const read = (u, c = code) => send(`${FS}${ROOT}/islands/${c}`, null, u?.token);
const commit = async (u, fields, mask, times, create) => {
  const w = { update: { name: `${ROOT}/islands/${code}`, fields }, currentDocument: create ? { exists: false } : { updateTime: (await read(u)).j.updateTime } };
  if (mask) w.updateMask = { fieldPaths: mask }; if (times.length) w.updateTransforms = times.map(fieldPath => ({ fieldPath, setToServerValue: "REQUEST_TIME" }));
  return send(`${FS}${ROOT}:commit`, { writes: [w] }, u.token);
};
const q = u => "`" + u.uid + "`", n = async u => (await read(u)).j.fields, sleep = ms => new Promise(r => setTimeout(r, ms));
const a = await signIn(), b = await signIn(); ok("匿名ログイン2人", true);
let r = await send(`https://securetoken.googleapis.com/v1/token?key=${K}`, { grant_type: "refresh_token", refresh_token: a.refresh }); ok("ログインの更新", r.ok && r.j.id_token, r.why);
r = await commit(a, { v: int(1), minutes: int(0), epoch: int(0), members: map({ [a.uid]: member(7000000000000000000n) }), sessions: map({}) }, null, ["active"], true); ok("島を作る", r.ok, r.why);
r = await read(b, "00000000"); ok("ない合言葉は404", r.status === 404, r.why);
r = await read(null); ok("ログインなしでは読めない", !r.ok);
r = await send(`${FS}${ROOT}/islands`, null, a.token); ok("一覧は取れない", !r.ok);
r = await commit(b, { members: map({ [b.uid]: member(7) }) }, [`members.${q(b)}`], []); ok("合言葉で入る", r.ok, r.why);
r = await commit(a, { sessions: map({ [a.uid]: map({ p: int(1) }) }) }, [`sessions.${q(a)}.p`], [`sessions.${q(a)}.s`]); ok("Aが1分を始める", r.ok, r.why);
r = await commit(b, { sessions: map({ [b.uid]: map({ p: int(30) }) }) }, [`sessions.${q(b)}.p`], [`sessions.${q(b)}.s`]); ok("Bが30分を始める", r.ok, r.why);
const fin = () => commit(a, { minutes: int(1), members: map({ [a.uid]: member(7000000000000000000n, 1, 0, 20261231, 1) }) }, ["minutes", `members.${q(a)}`, `sessions.${q(a)}`], ["active"]);
r = await fin(); ok("時間前の完走は弾く", !r.ok);
await sleep(63e3);
r = await fin(); ok("1分たったら完走できる", r.ok, r.why); ok("島に1分たまる", (await n(b)).minutes.integerValue === "1");
r = await commit(b, { minutes: int(0), epoch: int(1), last: map({ u: str(b.uid), n: int(7), c: str("touched"), m: int(1) }) }, ["minutes", "epoch", "last.u", "last.n", "last.c", "last.m", `sessions.${q(b)}`], ["last.at", "active"]); ok("Bが触って滅亡", r.ok, r.why);
const f = await n(a); ok("Aからも0分に見える", f.minutes.integerValue === "0" && f.epoch.integerValue === "1");
for (const u of [a, b]) { r = await commit(u, {}, [`members.${q(u)}`, `sessions.${q(u)}`], []); ok("島を出る", r.ok, r.why); }
for (const u of [a, b]) { r = await send(`https://identitytoolkit.googleapis.com/v1/accounts:delete?key=${K}`, { idToken: u.token }); ok("匿名の登録を消す", r.ok, r.why); }
process.exit(bad ? 1 : 0);
