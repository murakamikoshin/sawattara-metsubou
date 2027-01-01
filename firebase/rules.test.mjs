// 共同の島の規則。アプリが書く形は全部通り、時間の水増しと他人の書き換えは全部弾かれることを確かめる。
import { test, before, beforeEach, after } from "node:test";
import { readFileSync } from "node:fs";
import { initializeTestEnvironment as env, assertSucceeds as ok, assertFails as ng } from "@firebase/rules-unit-testing";
import { doc, getDoc, setDoc, updateDoc, deleteDoc, getDocs, collection, serverTimestamp as now, deleteField as del, Timestamp } from "firebase/firestore";
let E; const C = "48271936", ago = m => Timestamp.fromMillis(Date.now() - m * 60e3);
before(async () => { E = await env({ projectId: "demo-metsubou", firestore: { rules: readFileSync("firestore.rules", "utf8") } }); });
after(() => E.cleanup()); beforeEach(() => E.clearFirestore());
const at = u => doc(E.authenticatedContext(u).firestore(), "islands", C);
const m = (o = {}) => ({ n: 3, m: 0, e: 0, d: 0, t: 0, ...o });
const base = (o = {}) => ({ v: 1, minutes: 100, epoch: 0, members: { a: m({ m: 60 }), b: m({ m: 40 }) }, sessions: {}, active: ago(60), ...o });
const seed = o => E.withSecurityRulesDisabled(c => setDoc(doc(c.firestore(), "islands", C), base(o)));
const fin = (o = {}) => ({ minutes: 125, "members.a": m({ m: 85, d: 20261231, t: 25 }), "sessions.a": del(), active: now(), ...o });
const dm = (o = {}) => ({ minutes: 0, epoch: 1, last: { u: "a", n: 3, c: "touched", m: 100, at: now() }, "sessions.a": del(), active: now(), ...o });
const S = (min, p = 25) => ({ sessions: { a: { s: ago(min), p } } });

test("作る", async () => {
  const d = { v: 1, minutes: 0, epoch: 0, members: { a: m() }, sessions: {}, active: now() };
  await ng(setDoc(at("a"), { ...d, minutes: 500 })); await ng(setDoc(at("a"), { ...d, members: { a: m(), b: m() } })); await ng(setDoc(at("a"), { ...d, members: { a: m({ m: 9 }) } })); await ng(setDoc(at("a"), { ...d, extra: 1 }));
  await ng(setDoc(doc(E.authenticatedContext("a").firestore(), "islands", "abc"), d)); await ng(setDoc(doc(E.unauthenticatedContext().firestore(), "islands", C), d));
  await ok(setDoc(at("a"), d)); });
test("読む: 合言葉で1つだけ。一覧は不可", async () => { await seed(); await ok(getDoc(at("z"))); await ng(getDocs(collection(E.authenticatedContext("a").firestore(), "islands"))); await ng(getDoc(doc(E.unauthenticatedContext().firestore(), "islands", C))); await ng(deleteDoc(at("a"))); });
test("入る", async () => { await seed({ epoch: 2 }); await ng(updateDoc(at("c"), { "members.c": m({ e: 0 }) })); await ng(updateDoc(at("c"), { "members.c": m({ e: 2, m: 50 }) })); await ng(updateDoc(at("c"), { "members.d": m({ e: 2 }) })); await ng(updateDoc(at("c"), { "members.c": m({ e: 2, n: -1 }) })); await ng(updateDoc(at("c"), { "members.c": m({ e: 2, n: "名前" }) })); await ok(updateDoc(at("c"), { "members.c": m({ e: 2, n: 7000000000000000 }) })); });
test("6人目は入れない", async () => { await seed({ members: Object.fromEntries("abcde".split("").map(k => [k, m()])) }); await ng(updateDoc(at("f"), { "members.f": m() })); });
test("出る: 自分だけ", async () => { await seed(S(1)); await ng(updateDoc(at("a"), { "members.b": del() })); await ok(updateDoc(at("b"), { "members.b": del() })); await ok(updateDoc(at("a"), { "members.a": del(), "sessions.a": del() })); });
test("始める", async () => { await seed(); await ng(updateDoc(at("a"), { "sessions.a": { s: ago(60), p: 25 } })); await ng(updateDoc(at("a"), { "sessions.b": { s: now(), p: 25 } })); await ng(updateDoc(at("a"), { "sessions.a": { s: now(), p: 0 } })); await ng(updateDoc(at("z"), { "sessions.z": { s: now(), p: 25 } })); await ok(updateDoc(at("a"), { "sessions.a.p": 25, "sessions.a.s": now() })); });
test("完走: 時間が過ぎていれば足せる", async () => { await seed(S(26)); await ok(updateDoc(at("a"), fin())); });
test("完走: 早すぎる", async () => { await seed(S(24)); await ng(updateDoc(at("a"), fin())); });
test("完走: 始めていない", async () => { await seed(); await ng(updateDoc(at("a"), fin())); });
test("完走: 水増し", async () => { await seed(S(26)); await ng(updateDoc(at("a"), fin({ minutes: 600 }))); await ng(updateDoc(at("a"), fin({ "members.a": m({ m: 600, d: 1, t: 25 }) }))); await ng(updateDoc(at("a"), { ...fin(), "sessions.a": { s: ago(26), p: 25 } })); await ng(updateDoc(at("a"), fin({ "members.b": m({ m: 0 }) }))); await ng(updateDoc(at("b"), fin())); });
test("完走: 同じ集中を2回送れない", async () => { await seed(S(26)); await ok(updateDoc(at("a"), fin())); await ng(updateDoc(at("a"), fin({ minutes: 150, "members.a": m({ m: 110, d: 20261231, t: 50 }) }))); });
test("完走: 上限は30時間", async () => { await seed({ minutes: 1790, ...S(26) }); await ng(updateDoc(at("a"), fin({ minutes: 1815 }))); await ok(updateDoc(at("a"), fin({ minutes: 1800 }))); });
test("完走: 仲間の滅亡のあとは、やり直した島に0から足す", async () => { await seed({ minutes: 0, epoch: 1, ...S(26) }); await ng(updateDoc(at("a"), fin({ minutes: 25, "members.a": m({ e: 1, m: 85, d: 1, t: 25 }) }))); await ok(updateDoc(at("a"), fin({ minutes: 25, "members.a": m({ e: 1, m: 25, d: 1, t: 25 }) }))); });
test("滅亡", async () => { await seed(S(5)); await ng(updateDoc(at("a"), dm({ minutes: 50 }))); await ng(updateDoc(at("a"), dm({ epoch: 5 }))); await ng(updateDoc(at("a"), dm({ last: { u: "b", n: 3, c: "touched", m: 100, at: now() } }))); await ng(updateDoc(at("a"), dm({ last: { u: "a", n: 3, c: "すきな言葉", m: 100, at: now() } }))); await ng(updateDoc(at("b"), dm({ last: { u: "b", n: 3, c: "touched", m: 100, at: now() } }))); await ok(updateDoc(at("a"), dm())); });
test("ほかの場所は触れない", async () => { const f = E.authenticatedContext("a").firestore(); await ng(getDoc(doc(f, "x", "y"))); await ng(setDoc(doc(f, "x", "y"), { a: 1 })); });
