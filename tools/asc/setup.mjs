// App Store Connect の登録。store/only.txt に書いた段だけを動かす(空なら全部)。何度動かしても同じ結果になる。
// 個人の情報(連絡先)は出力しない。公開リポジトリのログは誰でも読める。
import { readFileSync, existsSync, readdirSync } from "node:fs";
import { get, post, patch, del, api, one, many, attempt, upload, theApp, failures } from "./api.mjs";
const only = (existsSync("store/only.txt") ? readFileSync("store/only.txt", "utf8") : "").split(/[\s,]+/).filter(Boolean);
const step = async (n, f) => { if (!only.length || only.includes(n)) { console.log(`== ${n}`); await f(); } };
const L = JSON.parse(readFileSync("store/listing.json", "utf8")), P = JSON.parse(readFileSync("store/products.json", "utf8"));
const { app, version } = await theApp();
console.log("アプリ", app.id, app.attributes.name, "版", version?.attributes.versionString, version?.attributes.appStoreState);

await step("version", async () => {
  await attempt("版と自動配信", () => patch(`/v1/appStoreVersions/${version.id}`, "appStoreVersions", version.id, { versionString: "1.0.0", copyright: "2026 Koshin Studio", releaseType: "AFTER_APPROVAL" }));
  await attempt("権利の申告", () => patch(`/v1/apps/${app.id}`, "apps", app.id, { contentRightsDeclaration: "DOES_NOT_USE_THIRD_PARTY_CONTENT" }));
});

await step("info", async () => {
  const info = (await get(`/v1/apps/${app.id}/appInfos`)).data[0];
  await attempt("カテゴリ", () => patch(`/v1/appInfos/${info.id}`, "appInfos", info.id, undefined, { primaryCategory: one("appCategories", "PRODUCTIVITY"), secondaryCategory: one("appCategories", "EDUCATION") }));
  const loc = (await get(`/v1/appInfos/${info.id}/appInfoLocalizations`)).data.find(x => x.attributes.locale === "ja");
  await attempt("名前とサブタイトル", () => patch(`/v1/appInfoLocalizations/${loc.id}`, "appInfoLocalizations", loc.id, { name: L.name, subtitle: L.subtitle, privacyPolicyUrl: L.privacy }));
});

await step("age", async () => {
  const info = (await get(`/v1/apps/${app.id}/appInfos`)).data[0], d = (await get(`/v1/appInfos/${info.id}/ageRatingDeclaration`)).data, a = {};
  const YES = { advertising: true }, SET = { violenceCartoonOrFantasy: "INFREQUENT_OR_MILD" };
  const FLAG = /^(advertising|gambling|lootBox|unrestrictedWebAccess|userGeneratedContent|messagingAndChat|parentalControls|ageAssurance|healthOrWellnessTopics|locationSharing|dating.*|social.*)$/;
  for (const k of Object.keys(d.attributes)) { if (/override|korea|grac|kidsAgeBand|developerAgeRatingInfoUrl/i.test(k)) continue; a[k] = YES[k] ?? SET[k] ?? (typeof d.attributes[k] === "boolean" || FLAG.test(k) ? false : "NONE"); }
  await attempt("年齢", async () => {
    // 質問は増えることがある。真偽で答える項目は、断られたら「いいえ」に直して出し直す
    for (let i = 0; i < 12; i++) try { await patch(`/v1/ageRatingDeclarations/${d.id}`, "ageRatingDeclarations", d.id, a); break; } catch (e) {
      const k = e.message.match(/attribute '(\w+)'\. Expected a BOOLEAN/)?.[1]; if (!k) throw e; a[k] = false;
    }
    console.log("  ", JSON.stringify(a));
  });
});

await step("price", async () => {
  await attempt("無料", async () => {
    const pt = (await get(`/v1/apps/${app.id}/appPricePoints?filter[territory]=JPN&limit=5`)).data.find(x => Number(x.attributes.customerPrice) === 0);
    await post("/v1/appPriceSchedules", "appPriceSchedules", undefined, { app: one("apps", app.id), baseTerritory: one("territories", "JPN"), manualPrices: many("appPrices", ["${p}"]) },
      [{ type: "appPrices", id: "${p}", attributes: { startDate: null }, relationships: { appPricePoint: one("appPricePoints", pt.id) } }]);
  });
  await attempt("日本だけで配信", async () => {
    const ts = (await get("/v1/territories?limit=200")).data.map(t => t.id);
    await post("/v2/appAvailabilities", "appAvailabilities", { availableInNewTerritories: false }, { app: one("apps", app.id), territoryAvailabilities: many("territoryAvailabilities", ts.map(t => "${" + t + "}")) },
      ts.map(t => ({ type: "territoryAvailabilities", id: "${" + t + "}", attributes: { available: t === "JPN" }, relationships: { territory: one("territories", t) } })));
  });
});

const jaText = async () => (await get(`/v1/appStoreVersions/${version.id}/appStoreVersionLocalizations`)).data.find(x => x.attributes.locale === "ja");
await step("text", async () => {
  const loc = await jaText();
  await attempt("説明文", () => patch(`/v1/appStoreVersionLocalizations/${loc.id}`, "appStoreVersionLocalizations", loc.id, { description: L.description, keywords: L.keywords, promotionalText: L.promo, supportUrl: L.support, marketingUrl: L.marketing }));
});

await step("shots", async () => {
  const loc = await jaText(), sets = (await get(`/v1/appStoreVersionLocalizations/${loc.id}/appScreenshotSets`)).data, T = "APP_IPHONE_67";
  await attempt("ストア画像", async () => {
    const files = readdirSync("store/shots").filter(f => /\.(png|jpg)$/.test(f)).sort(); if (!files.length) throw new Error("画像がない");
    const set = sets.find(s => s.attributes.screenshotDisplayType === T) || (await post("/v1/appScreenshotSets", "appScreenshotSets", { screenshotDisplayType: T }, { appStoreVersionLocalization: one("appStoreVersionLocalizations", loc.id) })).data;
    for (const o of (await get(`/v1/appScreenshotSets/${set.id}/appScreenshots`)).data) await del(`/v1/appScreenshots/${o.id}`);
    for (const f of files) await upload("appScreenshots", { appScreenshotSet: one("appScreenshotSets", set.id) }, `store/shots/${f}`);
  });
});

await step("iap", async () => {
  const have = (await get(`/v1/apps/${app.id}/inAppPurchasesV2?limit=50`)).data;
  for (const p of P) {
    const productId = `com.koshin.metsubou.${p.id}`;
    let x = have.find(h => h.attributes.productId === productId);
    x ||= await attempt(`作る ${p.name}`, async () => (await post("/v2/inAppPurchases", "inAppPurchases", { name: p.name, productId, inAppPurchaseType: p.type, familySharable: false, reviewNote: "Home screen > 売店 (Shop, the 4th button at the bottom)." }, { app: one("apps", app.id) })).data);
    if (!x) continue;
    const loc = (await get(`/v2/inAppPurchases/${x.id}/inAppPurchaseLocalizations`)).data.find(l => l.attributes.locale === "ja");
    await attempt(`説明 ${p.name}`, () => loc ? patch(`/v1/inAppPurchaseLocalizations/${loc.id}`, "inAppPurchaseLocalizations", loc.id, { name: p.name, description: p.text })
      : post("/v1/inAppPurchaseLocalizations", "inAppPurchaseLocalizations", { locale: "ja", name: p.name, description: p.text }, { inAppPurchaseV2: one("inAppPurchases", x.id) }));
    await attempt(`値段 ${p.name} ${p.yen}円`, async () => {
      const now = await get(`/v2/inAppPurchases/${x.id}/iapPriceSchedule?include=manualPrices`).catch(() => null);
      if (now?.included?.length) return;
      let next = `/v2/inAppPurchases/${x.id}/pricePoints?filter[territory]=JPN&limit=200`, pt;
      while (next && !pt) { const r = await get(next); pt = r.data.find(q => Number(q.attributes.customerPrice) === Number(p.yen)); next = r.links?.next; }
      if (!pt) throw new Error("この値段が選べない");
      await post("/v1/inAppPurchasePriceSchedules", "inAppPurchasePriceSchedules", undefined, { inAppPurchase: one("inAppPurchases", x.id), baseTerritory: one("territories", "JPN"), manualPrices: many("inAppPurchasePrices", ["${p}"]) },
        [{ type: "inAppPurchasePrices", id: "${p}", attributes: { startDate: null }, relationships: { inAppPurchasePricePoint: one("inAppPurchasePricePoints", pt.id) } }]);
    });
    await attempt(`販売地域 ${p.name}`, () => post("/v1/inAppPurchaseAvailabilities", "inAppPurchaseAvailabilities", { availableInNewTerritories: false }, { inAppPurchase: one("inAppPurchases", x.id), availableTerritories: many("territories", ["JPN"]) }));
    const f = `store/iap/${p.id}.png`;
    if (existsSync(f)) await attempt(`審査用の画像 ${p.name}`, async () => {
      const old = await get(`/v2/inAppPurchases/${x.id}/appStoreReviewScreenshot`).catch(() => null);
      if (old?.data) await del(`/v1/inAppPurchaseAppStoreReviewScreenshots/${old.data.id}`);
      await upload("inAppPurchaseAppStoreReviewScreenshots", { inAppPurchaseV2: one("inAppPurchases", x.id) }, f);
    });
  }
  for (const h of (await get(`/v1/apps/${app.id}/inAppPurchasesV2?limit=50`)).data) console.log("  ", h.attributes.productId, h.attributes.state);
});

await step("gamecenter", async () => {
  let gc = (await get(`/v1/apps/${app.id}/gameCenterDetail`).catch(() => null))?.data;
  gc ||= await attempt("Game Centerを使う", async () => (await post("/v1/gameCenterDetails", "gameCenterDetails", {}, { app: one("apps", app.id) })).data);
  if (!gc) return;
  // 次の月曜0時(日本時間) = 日曜15時(UTC)
  const t = new Date(); t.setUTCHours(15, 0, 0, 0); while (t.getUTCDay() !== 0 || t < new Date(Date.now() + 3600e3)) t.setUTCDate(t.getUTCDate() + 1);
  const start = t.toISOString().replace(".000", "");
  const have = (await get(`/v1/gameCenterDetails/${gc.id}/gameCenterLeaderboards?limit=50`)).data;
  for (const b of [{ id: "metsubou.alive", ref: "Alive (weekly)", type: "MOST_RECENT_SCORE", ja: "生存中" }, { id: "metsubou.lost", ref: "Lost (weekly)", type: "BEST_SCORE", ja: "今週の滅亡" }]) {
    let x = have.find(h => h.attributes.vendorIdentifier === b.id);
    x ||= await attempt(`番付 ${b.ja}`, async () => (await post("/v1/gameCenterLeaderboards", "gameCenterLeaderboards", { referenceName: b.ref, vendorIdentifier: b.id, defaultFormatter: "INTEGER", submissionType: b.type, scoreSortType: "DESC", scoreRangeStart: "0", scoreRangeEnd: "500000", recurrenceStartDate: start, recurrenceDuration: "PT168H", recurrenceRule: "FREQ=WEEKLY;INTERVAL=1" }, { gameCenterDetail: one("gameCenterDetails", gc.id) })).data);
    if (!x) continue;
    console.log("  ", b.id, JSON.stringify(x.attributes));
    const loc = (await get(`/v1/gameCenterLeaderboards/${x.id}/localizations`)).data.find(l => l.attributes.locale === "ja");
    if (!loc) await attempt(`番付の名前 ${b.ja}`, () => post("/v1/gameCenterLeaderboardLocalizations", "gameCenterLeaderboardLocalizations", { locale: "ja", name: b.ja, formatterSuffix: "分", formatterSuffixSingular: "分" }, { gameCenterLeaderboard: one("gameCenterLeaderboards", x.id) }));
    const rel = (await get(`/v1/gameCenterLeaderboards/${x.id}/releases`).catch(() => ({ data: [] }))).data;
    if (!rel.length) await attempt(`番付の公開 ${b.ja}`, () => post("/v1/gameCenterLeaderboardReleases", "gameCenterLeaderboardReleases", undefined, { gameCenterDetail: one("gameCenterDetails", gc.id), gameCenterLeaderboard: one("gameCenterLeaderboards", x.id) }));
  }
  const av = await get(`/v1/appStoreVersions/${version.id}/gameCenterAppVersion`).catch(() => null);
  if (!av?.data) await attempt("この版でGame Centerを有効に", () => post("/v1/gameCenterAppVersions", "gameCenterAppVersions", undefined, { appStoreVersion: one("appStoreVersions", version.id) }));
});

await step("review", async () => {
  await attempt("審査の連絡先とメモ", async () => {
    const src = (await get("/v1/apps?filter[bundleId]=com.koshin.danmakumaker")).data[0]; let c;
    for (const v of (await get(`/v1/apps/${src.id}/appStoreVersions?limit=5`)).data) { const d = await get(`/v1/appStoreVersions/${v.id}/appStoreReviewDetail`).catch(() => null); if (d?.data?.attributes?.contactEmail) { c = d.data.attributes; break; } }
    if (!c) throw new Error("写す連絡先がない");
    const a = { contactFirstName: c.contactFirstName, contactLastName: c.contactLastName, contactPhone: c.contactPhone, contactEmail: c.contactEmail, demoAccountRequired: false, notes: readFileSync("store/review_notes.txt", "utf8") };
    const cur = await get(`/v1/appStoreVersions/${version.id}/appStoreReviewDetail`).catch(() => null);
    if (cur?.data) await patch(`/v1/appStoreReviewDetails/${cur.data.id}`, "appStoreReviewDetails", cur.data.id, a); else await post("/v1/appStoreReviewDetails", "appStoreReviewDetails", a, { appStoreVersion: one("appStoreVersions", version.id) });
  });
});
console.log(failures ? `${failures}件失敗` : "全部できた"); process.exit(failures ? 1 : 0);
