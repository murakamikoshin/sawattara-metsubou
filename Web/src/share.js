// 共有画像。滅亡届・号外・完成を1枚にまとめる。右下のQRはサイトの紹介ページへ
const M='"Shippori Mincho B1",serif', Z='"Zen Kaku Gothic New",sans-serif', RED='#d2201a', INK='#141414';
const img=async s=>{const i=new Image();i.src=s;await i.decode();return i};
async function foot(g){g.fillStyle=INK;g.textAlign='left';g.font='900 38px '+Z;g.fillText('触ったら滅亡',70,1362);g.font='500 28px '+Z;g.fillText('勉強・作業の集中タイマー',70,1406);const q=await img('qr.png');g.imageSmoothingEnabled=false;g.drawImage(q,890,1300,120,120);g.imageSmoothingEnabled=true}
const cover=(g,im,x,y,w,h)=>{const s=Math.max(w/im.width,h/im.height),sw=w/s,sh=h/s;g.drawImage(im,(im.width-sw)/2,(im.height-sh)/2,sw,sh,x,y,w,h)};
export async function shareImage(L){
  const im=await img(L.pic),c=document.createElement('canvas');c.width=1080;c.height=1440;const g=c.getContext('2d');await document.fonts.load('800 40px "Shippori Mincho B1"','滅亡');
  g.fillStyle='#fff';g.fillRect(0,0,1080,1440);g.fillStyle=INK;const line=(y,w=4)=>g.fillRect(70,y,940,w);
  if(L.kind=='extra'){
    g.fillRect(70,60,330,150);g.fillStyle='#fff';g.font='800 118px '+M;g.fillText('号外',108,180);g.fillStyle=INK;g.font='700 38px '+Z;g.textAlign='right';g.fillText(L.date,1010,160);g.textAlign='left';line(232,8);line(246,3);
    // Safariはcanvasのfilterが効かない版があるので、白黒は自分で作る
    const o=document.createElement('canvas');o.width=700;o.height=780;const q=o.getContext('2d');cover(q,im,0,0,700,780);const d=q.getImageData(0,0,700,780),D=d.data;for(let i=0;i<D.length;i+=4){const v=Math.max(0,Math.min(255,((D[i]*.3+D[i+1]*.59+D[i+2]*.11)-128)*1.2+128));D[i]=D[i+1]=D[i+2]=v}q.putImageData(d,0,0);g.drawImage(o,70,280);
    const t=[...L.name+'滅亡'],fs=Math.min(170,780/t.length);g.font=`800 ${fs}px `+M;g.textAlign='center';t.forEach((s,i)=>g.fillText(s,900,280+fs*(i+.86)));g.textAlign='left';g.font='500 36px '+Z;for(let i=0;i*26<L.text.length&&i<4;i++)g.fillText(L.text.slice(i*26,i*26+26),70,1124+i*52);
  }else if(L.kind=='clear'){
    g.font='800 104px '+M;g.fillText(L.name+'、',70,180);g.fillText('完成',70,300);g.font='500 34px '+Z;g.textAlign='right';g.fillText(L.date,1010,292);g.textAlign='left';line(336);cover(g,im,70,364,940,760);line(1150,2);g.font='500 34px '+Z;g.fillText('この島に使った集中',90,1210);g.font='900 48px '+Z;g.textAlign='right';g.fillText(L.time,990,1214);g.textAlign='left';line(1240);stamp(g,890,1010,'祝',true);
  }else{
    g.font='800 120px '+M;g.fillText('滅亡届',70,180);g.font='500 34px '+Z;g.textAlign='right';g.fillText(L.date,1010,175);g.textAlign='left';line(216);
    L.rows.forEach(([a,b],i)=>{const y=220+i*84;g.font='500 34px '+Z;g.fillText(a,90,y+54);g.font='700 42px '+Z;g.fillText(b,370,y+57,630);line(y+82,i==L.rows.length-1?4:2)});g.fillRect(340,220,2,84*L.rows.length);cover(g,im,70,662,940,590);stamp(g,850,1165,'滅亡');
  }
  g.fillStyle=INK;await foot(g);return c.toDataURL('image/jpeg',.9)}
function stamp(g,x,y,t,round){g.save();g.translate(x,y);g.rotate(-.1);g.strokeStyle=g.fillStyle=RED;g.lineWidth=12;g.textAlign='center';g.font=`800 ${round?120:112}px `+M;if(round){g.beginPath();g.arc(0,0,96,0,7);g.fillStyle='#fff';g.fill();g.stroke();g.fillStyle=RED;g.fillText(t,0,42)}else{g.strokeRect(-150,-80,300,160);g.fillText(t,0,40)}g.restore();g.textAlign='left'}
