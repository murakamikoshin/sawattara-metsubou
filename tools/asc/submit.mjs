// 審査への提出。store/submit.json に書いたとおりに動く。
//   {"build": 3, "submit": false}  ビルドを版に付けて、足りないものがないかを見るだけ
//   {"build": 3, "submit": true}   課金と番付も一緒に審査へ出す
//   {}                             いまの状態を出すだけ
import { readFileSync } from "node:fs";
import { api, get, post, patch, one, theApp } from "./api.mjs";
const req = JSON.parse(readFileSync("store/submit.json", "utf8")), sleep = ms => new Promise(r => setTimeout(r, ms));
const { app, version, versions } = await theApp();
const iaps = async () => (await get(`/v1/apps/${app.id}/inAppPurchasesV2?limit=50`)).data;
const builds = async () => (await get(`/v1/builds?filter[app]=${app.id}&limit=10&sort=-uploadedDate`)).data;

async function report() {
  for (const v of (await theApp()).versions) {
    const b = (await get(`/v1/appStoreVersions/${v.id}/build`).catch(() => null))?.data;
    console.log(`版 ${v.attributes.versionString} 状態=${v.attributes.appStoreState} 配信=${v.attributes.releaseType} ビルド=${b?.attributes.version ?? "なし"}`);
  }
  for (const b of await builds()) console.log(`ビルド ${b.attributes.version} ${b.attributes.processingState} 暗号の申告=${b.attributes.usesNonExemptEncryption}`);
  const n = {}; for (const p of await iaps()) (n[p.attributes.state] ||= []).push(p.attributes.productId.replace("com.koshin.metsubou.", ""));
  for (const [s, l] of Object.entries(n)) console.log(`課金 ${s} ${l.length}個: ${l.join(" ")}`);
  const vs = (await theApp()).versions[0], vb = (await get(`/v1/appStoreVersions/${vs.id}/build`).catch(() => null))?.data;
  console.log(`::notice::版=${vs.attributes.appStoreState} 配信=${vs.attributes.releaseType} ビルド=${vb?.attributes.version ?? "なし"} 課金=${Object.entries(n).map(([s, l]) => s + l.length)}`);
  const img = {}, count = a => { const k = a.assetDeliveryState.state + " " + (a.assetDeliveryState.errors || []).map(e => e.code); img[k] = (img[k] || 0) + 1; };
  for (const p of await iaps()) { const r = await get(`/v2/inAppPurchases/${p.id}/appStoreReviewScreenshot`).catch(() => null); if (r?.data) count(r.data.attributes); }
  console.log("課金の画像", JSON.stringify(img));
  for (const l of (await get(`/v1/appStoreVersions/${versions[0].id}/appStoreVersionLocalizations`)).data) for (const s of (await get(`/v1/appStoreVersionLocalizations/${l.id}/appScreenshotSets`)).data)
    console.log("ストア画像", l.attributes.locale, s.attributes.screenshotDisplayType, (await get(`/v1/appScreenshotSets/${s.id}/appScreenshots`)).data.map(x => x.attributes.assetDeliveryState.state).join(" "));
  for (const s of (await get(`/v1/reviewSubmissions?filter[app]=${app.id}&filter[platform]=IOS&limit=5`)).data) {
    const items = (await get(`/v1/reviewSubmissions/${s.id}/items?limit=50`)).data;
    console.log(`提出 ${s.attributes.state} ${s.attributes.submittedDate ?? ""} 中身${items.length}件: ${items.map(i => i.attributes.state).join(" ")}`);
  }
}

// 課金を1つ選んで、中身を全部見る
async function inspect() {
  for (const p of (await iaps()).slice(0, 2)) {
    console.log("==", p.attributes.productId, JSON.stringify(p.attributes));
    for (const u of [`/v2/inAppPurchases/${p.id}/versions`, `/v2/inAppPurchases/${p.id}/inAppPurchaseLocalizations`, `/v2/inAppPurchases/${p.id}/iapPriceSchedule?include=manualPrices,baseTerritory`, `/v2/inAppPurchases/${p.id}/inAppPurchaseAvailability?include=availableTerritories`, `/v2/inAppPurchases/${p.id}/appStoreReviewScreenshot`]) {
      const r = await get(u).catch(e => ({ data: e.message })), f = x => x?.attributes ? { id: x.id, ...x.attributes } : x;
      console.log(u.split("/").pop().split("?")[0], JSON.stringify([].concat(r.data).map(f), (k, v) => /Url|asset$|uploadOperations|imageAsset/.test(k) ? undefined : v), JSON.stringify((r.included || []).slice(0, 3).map(f)));
      if (u.endsWith("versions")) for (const v of [].concat(r.data)) if (v.id) console.log("  versionの説明", JSON.stringify((await get(`/v1/inAppPurchaseVersions/${v.id}/localizations`).catch(e => ({ data: e.message }))).data.map?.(f)));
    }
  }
}
if (req.inspect) { await inspect(); process.exit(0); }
// {"boards": ["2026-12-27T15:00:00Z", ...]} 番付の開始日時を変える。先に書いたものから試し、通ったところで止める
if (req.boards) {
  const gc = (await get(`/v1/apps/${app.id}/gameCenterDetail`)).data, out = [];
  for (const b of (await get(`/v1/gameCenterDetails/${gc.id}/gameCenterLeaderboards?limit=50`)).data) {
    for (const at of req.boards) {
      try { await patch(`/v1/gameCenterLeaderboards/${b.id}`, "gameCenterLeaderboards", b.id, { recurrenceStartDate: at, recurrenceDuration: "PT168H", recurrenceRule: "FREQ=DAILY;INTERVAL=7" }); break; }
      catch (e) { console.log(`::notice::${b.attributes.vendorIdentifier} ${at} は不可: ${e.message.slice(0, 300)}`); }
    }
    const a = (await get(`/v1/gameCenterLeaderboards/${b.id}`)).data.attributes;
    console.log(`::notice::${a.vendorIdentifier} 開始=${a.recurrenceStartDate} 期間=${a.recurrenceDuration} くり返し=${a.recurrenceRule}`);
  }
  process.exit(0);
}
// {"cancel": true} 審査待ち・審査中の提出を取り下げる。もう通っていたら何もしない
if (req.cancel) {
  await report();
  const live = (await get(`/v1/reviewSubmissions?filter[app]=${app.id}&filter[platform]=IOS&filter[state]=WAITING_FOR_REVIEW,IN_REVIEW,UNRESOLVED_ISSUES&limit=5`)).data;
  if (!live.length) { console.log("::error::取り下げられる提出がない"); process.exit(1); }
  for (const s of live) await patch(`/v1/reviewSubmissions/${s.id}`, "reviewSubmissions", s.id, { canceled: true });
  console.log("取り下げた"); await sleep(20000); await report();
  console.log("::notice::" + (await theApp()).versions.map(v => `版 ${v.attributes.versionString} ${v.attributes.appStoreState}`).join(" / ") + " 課金 " + [...new Set((await iaps()).map(x => x.attributes.state))].join(","));
  process.exit(0);
}
if (!req.build) { await report(); process.exit(0); }
if (!version) { console.log(`直せる版がない: ${versions.map(v => v.attributes.appStoreState)}`); await report(); process.exit(1); }
let build;
for (let i = 0; i < 25; i++) {
  build = (await builds()).find(b => b.attributes.version === String(req.build));
  const s = build?.attributes.processingState; if (s === "VALID") break;
  if (s === "FAILED" || s === "INVALID") throw new Error(`ビルド${req.build}は${s}`);
  console.log("ビルドの処理待ち", s ?? "まだ届いていない"); await sleep(60e3);
}
if (build?.attributes.processingState !== "VALID") throw new Error("ビルドの処理が終わらない");
await api("PATCH", `/v1/appStoreVersions/${version.id}/relationships/build`, { data: { type: "builds", id: build.id } });
console.log("ビルドを付けた", req.build);
await report();
if (!req.submit) process.exit(0);

// 最初の版の課金は、版と同じ提出に入れる。入れたものを外すと課金が宙に浮くことがあるので、全部そろってから入れる
const products = await iaps(), drafts = [];
for (const p of products) {
  const v = (await get(`/v2/inAppPurchases/${p.id}/versions?limit=10`)).data.sort((a, b) => b.attributes.version - a.attributes.version)[0]; // 取り下げたあとは状態の名前が変わるので、提出できるかは商品の状態で決める
  if (p.attributes.state !== "READY_TO_SUBMIT" || !v) throw new Error(`${p.attributes.productId} が出せる状態でない: ${p.attributes.state} / ${v?.attributes.state}`);
  if (!drafts.length) console.log(`::notice::課金の版の状態 ${v.attributes.version} ${v.attributes.state}`);
  drafts.push({ name: p.attributes.productId, id: v.id, state: v.attributes.state });
}
if (drafts.length !== 17) throw new Error(`課金が17個でなく${drafts.length}個`);
const sub = (await get(`/v1/reviewSubmissions?filter[app]=${app.id}&filter[platform]=IOS&filter[state]=READY_FOR_REVIEW&limit=5`)).data[0]
  || (await post("/v1/reviewSubmissions", "reviewSubmissions", { platform: "IOS" }, { app: one("apps", app.id) })).data;
const have = JSON.stringify((await get(`/v1/reviewSubmissions/${sub.id}/items?limit=50&include=appStoreVersion,inAppPurchaseVersion`)).data);
let bad = 0;
const add = async (label, key, type, id) => {
  if (have.includes(id)) return console.log("  もう入っている", label);
  try { await post("/v1/reviewSubmissionItems", "reviewSubmissionItems", undefined, { reviewSubmission: one("reviewSubmissions", sub.id), [key]: one(type, id) }); console.log("  入れた", label); }
  catch (e) { bad++; console.log(`::error::${label}: ${e.message}`); }
};
await add("版", "appStoreVersion", "appStoreVersions", version.id);
if (!bad) for (const d of drafts) await add(d.name, "inAppPurchaseVersion", "inAppPurchaseVersions", d.id);
if (bad) { console.log("提出はしていない"); await report(); process.exit(1); }
await patch(`/v1/reviewSubmissions/${sub.id}`, "reviewSubmissions", sub.id, { submitted: true });
console.log("::notice::審査に出した"); await sleep(5000); await report();
