// アプリ本体(Swift)との窓口。ブラウザで開いたときは mock.js が同じ形で答える。
const h=globalThis.webkit?.messageHandlers?.app;
const subs=[];
export const on=f=>subs.push(f);
globalThis.fromNative=e=>{for(const f of subs)f(e)};
export const call=async(name,args={})=>h?h.postMessage({name,...args}):globalThis.MOCK(name,args);
