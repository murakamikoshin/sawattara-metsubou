// おまかせの名前。番号は Swift の Core/Shikona と同じ並び(変えると、ほかの人の表示が変わる)。アプリからは文字で届く
export const A=['眠い','無口な','はやい','静かな','固い','遠い','まじめな','のんきな','赤い','青い','小さな','速い'];
export const B=['机','灯台','ヤシ','汽車','港','石垣','煙突','羊','船長','屋根','大工','えんぴつ'];
export const COUNT=A.length*B.length;
export const shikona=i=>typeof i=='string'?i:A[Math.floor(i/B.length)%A.length]+B[i%B.length];
