// 島の3D世界。three.js + Blenderのモデル(models.js)
import * as T from 'three';
import {EffectComposer} from 'three/addons/postprocessing/EffectComposer.js';
import {RenderPass} from 'three/addons/postprocessing/RenderPass.js';
import {UnrealBloomPass} from 'three/addons/postprocessing/UnrealBloomPass.js';
import {OutputPass} from 'three/addons/postprocessing/OutputPass.js';
const {sin,cos,PI,hypot,atan2,min,max,random,floor,abs,pow}=Math, TAU=PI*2;
const cl=(x,a=0,b=1)=>min(b,max(a,x)), ss=(a,b,x)=>{x=cl((x-a)/(b-a));return x*x*(3-2*x)}, mix=(a,b,t)=>a+(b-a)*t;
let seed=7; const R=()=>{seed=(seed*16807)%2147483647;return seed/2147483647};
const hash=(x,y)=>{const s=sin(x*127.1+y*311.7)*43758.5453;return s-floor(s)};
const noise=(x,y)=>{const i=floor(x),j=floor(y),f=x-i,g=y-j,u=f*f*(3-2*f),v=g*g*(3-2*g);return mix(mix(hash(i,j),hash(i+1,j),u),mix(hash(i,j+1),hash(i+1,j+1),u),v)};
// ステージごとの島。地形・街の並び・建物・終盤の姿まで、島ごとに別物にする
//  hill:段丘[x,z] mts:山[x,z,半径,高さ,種類] lake:池[x,z,半径] ice:凍った池 river:川の折れ線 bays:入り江[角度,幅,深さ]
//  lay:街の並び(grid 碁盤/ring 輪/wild ばらばら) c:街の中心 marks:目玉の建物[種類,x,z,向き,大きさ,いつ(h),周りの空き]
const E0=['無人島','焚き火'];
export const STAGES={
 south:{name:'南の島',eras:[...E0,'小屋','畑','村','港町','城下町','工場','都市','宇宙港'],ph:[1,2.3,0],hill:[-1.2,-4.3],mts:[[5.2,-5,2.5,2.5,'rock']],lay:'grid',rot:.32,c:[.2,1.6],
  grass:['#6fb552','#8fcc5c','#57a04c'],sand:['#f4dba0','#e2bd7c'],cliff:['#b98a5a','#9a6d47'],road:['#c79b62','#a8997f','#cdbf9f','#d9d4c8','#6b7178'],
  hut:'hut',houses:['house_a','house_b','house_a'],town:['house_c','house_d'],mid:['midrise','midrise_b'],tall:['sky_a','sky_c','sky_b','sky_d'],farm:'field',crown:'castle',flora:['palm','rock','tree','bush','pine'],
  marks:[['church',.6,-.35,-.32,1,9,0],['factory',-6.7,1,1.25,1.12,30,1.85],['factory',-5.9,-1.35,1.55,.8,37,0],['pad',6.7,1.7,-.5,1.1,88,2.05]],rail:1,wheel:[2.7,6.55],mill:[-4.4,4.9],lh:1,smoke:[[-6.9,3.2,1.6],[-5.9,2.2,-1.1]],fin:'rocket',ships:2,sea:{}},
 snow:{name:'雪の島',eras:['雪原','焚き火','かまくら','牧場','山小屋の村','市場の町','氷の城','汽車の町','氷の塔','氷の都'],ph:[2.6,.4,1.7],amp:1.5,bays:[[2.75,.32,.2]],hill:[3.3,-4.1],mts:[[-3.4,-5.3,3.3,4.6,'rock'],[-6.6,-2.3,2.3,3.0,'rock']],lake:[-.2,2.5,2.35],ice:1,lay:'ring',c:[-.2,2.5],r0:3.15,
  grass:['#eaf2f8','#ffffff','#d3e3ef'],sand:['#cfdde6','#a7bcc9'],cliff:['#8499ab','#6d8296'],road:['#c3d2dd','#9fb1c0','#b9c8d4','#d5dfe6','#8b9cab'],snow:1,hut:'igloo',houses:['chalet'],town:['chalet_b','chalet'],mid:['onion','chalet_b'],tall:['ice_a','ice_b','ice_a'],farm:'pen',crown:'icepalace',flora:['pine','rock','pine','pine','pine'],thin:.3,
  tint:{chalet:['#fff','#ffdcc0','#e8cdbb'],onion:['#fff','#ffd7c9','#d3ecf5','#fff0c4']},marks:[],rail:1,lh:1,smoke:[],ships:1,sea:{deep:'#1b5f9e',shal:'#8fe3ee',hor:'#dcecf7',top:'#6aaee0'}},
 sakura:{name:'桜の島',eras:[...E0,'小屋','田んぼ','里','宿場町','城下町','門前町','塔の都','花の都'],ph:[.4,3.3,2.2],amp:1.2,bays:[[1.15,.2,.2],[-2.9,.3,.14]],hill:[-3.5,-3.7],mts:[[4.0,-4.9,3.7,4.3,'fuji']],river:[[2.6,-1.2],[1.2,.9],[2.9,3.3],[2.3,5.6],[4.4,12.5]],lay:'grid',rot:0,c:[-2.2,2.0],av:-3.5,
  grass:['#8ccf6a','#a8dd7c','#73bd62'],sand:['#f3e2b8','#e3c98f'],cliff:['#a89078','#8a745f'],road:['#dcc79a','#d9c8a2','#ece0c2','#cbb98f','#ece0c2'],hut:'hut',houses:['wa_a'],town:['wa_b','wa_a'],mid:['wa_b','wa_c'],tall:['pagoda','wa_c','yagura','wa_c'],ts:1.12,farm:'paddy',crown:'tenshu',flora:['pine','rock','sakura','bush','sakura'],
  tint:{sakura:['#fff','#fff','#ffe9f1','#fff6e8'],wa_c:['#fff','#ffe9d8']},marks:[['chaya',-.4,4.7,.3,1.1,3,0],['torii',-3.5,.35,0,.95,9,.7],['bridge',2.05,2.1,.5,1.0,5,1.0],['pagoda',5.7,1.6,.3,1.75,14,1.5],['torii',-1.6,12.3,.25,2.1,92,0,-.35]],smoke:[],ships:0,sea:{deep:'#127a9a',shal:'#7fe3d2',hor:'#ffe3ec',top:'#6ab8e8'}},
 candy:{name:'お菓子の島',eras:[...E0,'カップケーキ','いちご畑','おやつ村','焼き菓子の町','ケーキの城','チョコの町','アイスの都','お菓子の国'],ph:[0,1.57,0],amp:.35,bays:[[-1.5708,.42,.4],[1.5708,.3,-.17]],hill:[0,-.6],hr:.86,mts:[[-5.2,-4.6,2.3,2.7,'choco']],lay:'ring',c:[0,-.6],r0:4.25,
  grass:['#bdeed0','#d4f6de','#a6e2c2'],sand:['#f6dba6','#e8c486'],cliff:['#8a5433','#6a3e25'],road:['#f3d9b4','#ffd0df','#fff3f6','#8a5433','#b07a50'],hut:'cupcake',houses:['ginger_a','cupcake'],town:['ginger_b','cupcake'],mid:['donut','ginger_b','macaron'],tall:['icecream','macaron','choco','icecream'],farm:'berry',crown:'cake',flora:['lolli','gumdrop','lolli','gumdrop','lolli'],
  tint:{lolli:['#fff','#bfe8ff','#fff2a8','#c9ffd4'],gumdrop:['#fff','#bfe8ff','#fff2a8','#c9ffd4','#e3c8ff'],cupcake:['#fff','#d9f3ff','#fff4c4','#e6dcff'],icecream:['#fff','#ffe3ee','#dff3ff','#fff4cf'],choco:['#fff','#fff','#ffe9d2'],donut:['#fff','#d9f3ff','#fff4c4']},marks:[['parfait',5.2,-4.3,0,1.05,90,1.9]],rail:1,wheel:[0,7.3],smoke:[],ships:0,sea:{deep:'#e2769c',shal:'#ffc6d8',hor:'#fff1e4',top:'#86cdf5',hg:'#f0a8c0'}},
 volcano:{name:'火山の島',eras:['火山島','焚き火','岩屋','鉱山','炭鉱の村','鍛冶の町','砦','製鉄所','鋼の都','飛行船の都'],ph:[5.2,1.1,3.9],amp:.55,mts:[[0,-1.4,4.7,6.2,'lava']],lay:'ring',c:[0,-1.4],r0:5.35,a0:1.5,
  grass:['#4d4648','#5c5456','#3e383a'],sand:['#2f2b2d','#3c3638'],cliff:['#6e3a2c','#4c281f'],road:['#6b5a4e','#57504f','#6e6664','#3a3538','#7a6f6c'],hut:'hut',houses:['forge'],town:['furnace','forge','forge'],mid:['iron_b','furnace'],tall:['iron_a','iron_b','iron_a'],farm:'mine',crown:'fort',at:[3.1,5.4,-.45,.98,2.25],flora:['rock','rock','pine','rock','pine'],thin:.45,
  tint:{hut:['#c9b3a5'],pine:['#a9c4a0','#8fb392'],rock:['#8d8488','#776e73'],forge:['#fff','#e8cfc4']},marks:[],rail:1,smoke:[],fin:'airship',glow:.75,ships:2,sea:{deep:'#0e5a70',shal:'#3cc0b0',hor:'#ffb890',top:'#35688c',hg:'#6a3a2a'}},
 desert:{name:'砂漠の島',eras:[...E0,'テント','オアシス','日干しれんがの村','隊商の町','ピラミッド','バザール','ドームの都','太陽の都'],ph:[4.1,5.0,.8],amp:1.1,sz:1.03,bays:[[2.45,.42,.4]],mts:[[-4.6,-4.4,3.1,2.9,'mesa']],lake:[1.0,2.3,2.15],lay:'wild',c:[1.0,2.3],
  grass:['#eab765','#f4cb80','#dc9d50'],sand:['#fbe3ac','#eec281'],cliff:['#cd7046','#b05a38'],road:['#f7dfa6','#f0cf8e','#fbe9bd','#e2b874','#fbe9bd'],hut:'tent',houses:['adobe_a'],town:['adobe_b','bazaar','adobe_a'],mid:['bazaar','dome','adobe_b'],tall:['dome','minaret','dome','minaret'],farm:'field',crown:'pyramid',at:[2.7,-5.0,.3,1.5,3.5],flora:['palm','rock','cactus','cactus','cactus'],thin:.62,oasis:1,
  tint:{dome:['#fff','#fff0dc','#ffe0c4'],adobe_a:['#fff','#ffd2a8','#fff0d8','#f7c0a0'],adobe_b:['#fff','#ffd9b0','#e6f3ee','#ffc4a4']},marks:[['sunspire',-1.7,-.9,.35,.95,90,1.7]],smoke:[],ships:0,sea:{deep:'#0c7f97',shal:'#5fe3c0',hor:'#ffe0b4',top:'#46b3cf',hg:'#d9a066'}}};
STAGES.co={...STAGES.south,name:'共同の島'};
let TH=STAGES.south;
const wrap=a=>atan2(sin(a),cos(a));
const edge=a=>{let e=1+(TH.amp??1)*(.07*sin(2*a+TH.ph[0])+.055*sin(3*a+TH.ph[1])+.03*sin(5*a+TH.ph[2])+.012*sin(11*a));for(const [b,w,d] of TH.bays||[])e-=d*Math.exp(-pow(wrap(a-b)/w,2));return 10.6*(TH.sz||1)*e};
const riv=(x,z)=>{let d=99;const p=TH.river;if(p)for(let i=1;i<p.length;i++){const [a,b]=p[i-1],[c,e]=p[i],q=cl(((x-a)*(c-a)+(z-b)*(e-b))/((c-a)**2+(e-b)**2));d=min(d,hypot(x-a-q*(c-a),z-b-q*(e-b)))}return d};
const MT={rock:(m,H,x,z)=>H*(1-m)*(.72+.5*noise(x*1.6,z*1.6)),fuji:(m,H)=>H*pow(1-m,1.55),choco:(m,H,x,z)=>H*(1-m)*(.8+.35*noise(x*1.6,z*1.6)),mesa:(m,H,x,z)=>{const q=m+.16*noise(x*1.3,z*1.3);return H*(.42*ss(.98,.86,q)+.34*ss(.7,.58,q)+.24*ss(.42,.32,q))},lava:(m,H,x,z)=>H*(m<.13?.83-.9*(.13-m):pow((1-m)/.87,1.35)*.86)*(.93+.14*noise(x*1.5,z*1.5))};
export function height(x,z){
  const r=hypot(x,z)/edge(atan2(z,x)); let h=mix(-3.2,.22,ss(1.32,.93,r)); h+=.5*ss(.885,.845,r);
  if(TH.hill){const q=TH.hr||1,d=(hypot(x-TH.hill[0],(z-TH.hill[1])*1.05)+.35*noise(x*.9,z*.9))/q; h+=.75*ss(3.9,3.3,d)+.75*ss(2.95,2.45,d)}
  for(const [a,b,R,H,k] of TH.mts){const m=hypot(x-a,z-b)/R;if(m<1)h+=max(0,MT[k](m,H,x,z))*ss(1.02,.88,r)}
  if(TH.lake){const [a,b,R]=TH.lake,d=hypot(x-a,z-b)+.5*noise(x*.8+3,z*.8);h=TH.ice?mix(h,.4,ss(R+.45,R-.1,d)):mix(h,-.75,ss(R+.5,R-.75,d))}
  if(TH.river)h=mix(h,min(h,-.55),ss(.85,.28,riv(x,z)));
  return h+.03*noise(x*2,z*2)*ss(.8,.7,r)*(TH.ice&&h<.45?0:1);
}
// 時代: 時間(h)
export const ERAS=[[0,'無人島'],[1/6,'焚き火'],[25/60,'小屋'],[1,'畑'],[4,'村'],[10,'港町'],[20,'城下町'],[30,'工場'],[50,'都市'],[100,'宇宙港']];
export const eraName=(s,k)=>STAGES[s].eras[k];
export const eraAt=h=>{let k=0;ERAS.forEach((e,i)=>{if(h>=e[0]-1e-6)k=i});return k};

const MOODS={
 day:{sun:[-.55,.75,.5],sc:'#fff0d2',si:3.1,hs:'#bfe6ff',hg:'#7fa58a',hi:1.55,deep:'#0b6f98',shal:'#3fd0c6',top:'#4aa9e0',hor:'#c9efef',night:.0,exp:1.0},
 morning:{sun:[-.8,.5,.42],sc:'#ffd9a0',si:3.4,hs:'#c4e4ff',hg:'#d99f80',hi:1.35,deep:'#0a7fae',shal:'#4fe0cf',top:'#1593dd',hor:'#bdf0f2',night:.0,exp:1.03},
 night:{sun:[.5,.8,.35],sc:'#9db8ff',si:1.15,hs:'#4a63b0',hg:'#2a3560',hi:1.15,deep:'#0b2350',shal:'#1f6f8c',top:'#0a1840',hor:'#274a86',night:1,exp:.95},
 storm:{sun:[-.5,.55,.75],sc:'#fff1dc',si:2.6,hs:'#a9b6e0',hg:'#5a6a86',hi:1.3,deep:'#1b3f7a',shal:'#4f9fc0',top:'#2b3f7d',hor:'#a7b4d8',night:.2,exp:.97}};

export function createWorld(canvas,stage='south',share){
  TH=STAGES[stage]; seed=7;
  const ren=share||new T.WebGLRenderer({canvas,antialias:true,powerPreference:'high-performance'});
  ren.toneMapping=T.NeutralToneMapping; ren.shadowMap.enabled=true; ren.shadowMap.type=T.PCFSoftShadowMap;
  const scene=new T.Scene(), cam=new T.PerspectiveCamera(28,1,1,900);
  const sun=new T.DirectionalLight(), hemi=new T.HemisphereLight(); sun.castShadow=true;
  sun.shadow.mapSize.set(2048,2048); Object.assign(sun.shadow.camera,{left:-15,right:15,top:15,bottom:-15,near:1,far:130}); sun.shadow.normalBias=.035; sun.shadow.bias=-.0004; sun.shadow.radius=2.5;
  scene.add(sun,sun.target,hemi);
  const U={t:{value:0},night:{value:0},sink:{value:0},sunD:{value:new T.Vector3()},deep:{value:new T.Color()},shal:{value:new T.Color()},top:{value:new T.Color()},hor:{value:new T.Color()},ring:{value:new T.Vector4(0,0,-1,0)},blob:{value:new T.Vector4(0,0,5,0)},hmap:{value:null},snow:{value:TH.snow||0},burn:{value:0},flash:{value:0}};

  const UG={value:0};
  // ---- 建物の共通マテリアル（窓の発光と焼いた陰影）
  const kit=new T.MeshStandardMaterial({vertexColors:true,roughness:.78,metalness:0});
  kit.onBeforeCompile=s=>{s.uniforms.uN=UG;s.uniforms.uS=U.snow;s.uniforms.uB=U.burn;
    s.vertexShader='attribute vec2 ga;varying vec2 vGa;varying float vUp;\n'+s.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvGa=ga;vec3 un=normal;\n#ifdef USE_INSTANCING\nun=mat3(instanceMatrix)*un;\n#endif\nvUp=normalize(un).y;');
    s.fragmentShader='uniform float uN,uS,uB;varying vec2 vGa;varying float vUp;\n'+s.fragmentShader
     .replace('#include <color_fragment>','#include <color_fragment>\nvec3 base=diffuseColor.rgb;float ao=vGa.y;diffuseColor.rgb*=mix(vec3(.30,.33,.46),vec3(1.),smoothstep(.12,.95,ao));\ndiffuseColor.rgb=mix(diffuseColor.rgb,mix(vec3(.16,.27,.36),base,.35),vGa.x*(1.-uN)*.75);\ndiffuseColor.rgb=mix(diffuseColor.rgb,vec3(.93,.97,1.)*mix(.72,1.,ao),uS*smoothstep(.42,.62,vUp)*(1.-vGa.x));\ndiffuseColor.rgb*=1.-.82*uB;')
     .replace('#include <emissivemap_fragment>','#include <emissivemap_fragment>\ntotalEmissiveRadiance+=mix(base,vec3(1.,.66,.28),.45*smoothstep(.12,-.05,base.b-base.r))*vGa.x*uN*2.1;');};
  const GEOS={}, c3=new T.Color(), GEO=new Proxy(GEOS,{get(o,k){if(o[k])return o[k];const m=window.MODELS[k];
    const b=Uint8Array.from(atob(m.d),c=>c.charCodeAt(0)), dv=new DataView(b.buffer), P=new Float32Array(m.n*3),N=new Int8Array(m.n*3),C=new Float32Array(m.n*3),G=new Uint8Array(m.n*2);
    for(let i=0,o=0;i<m.n;i++,o+=14){for(let j=0;j<3;j++){P[i*3+j]=dv.getInt16(o+j*2,true)/32767*m.s;N[i*3+j]=dv.getInt8(o+6+j)}
      c3.setRGB(b[o+9]/255,b[o+10]/255,b[o+11]/255,T.SRGBColorSpace);C[i*3]=c3.r;C[i*3+1]=c3.g;C[i*3+2]=c3.b;G[i*2]=b[o+12];G[i*2+1]=b[o+13]}
    const g=new T.BufferGeometry(); g.setAttribute('position',new T.BufferAttribute(P,3));g.setAttribute('normal',new T.BufferAttribute(N,3,true));g.setAttribute('color',new T.BufferAttribute(C,3));g.setAttribute('ga',new T.BufferAttribute(G,2,true)); return o[k]=g}});
  const one=(k,p=isle)=>{const m=new T.Mesh(GEO[k],kit);m.castShadow=m.receiveShadow=true;p.add(m);return m};

  // ---- 島
  const isle=new T.Group(); scene.add(isle);
  const SZ=30, SEG=190, tg=new T.PlaneGeometry(SZ,SZ,SEG,SEG).rotateX(-PI/2), tp=tg.attributes.position;
  for(let i=0;i<tp.count;i++) tp.setY(i,height(tp.getX(i),tp.getZ(i))); tg.computeVertexNormals();
  const TX=1024, ROT=TH.rot||0, SP=1.24;
  const RX=(x,z)=>[x*cos(ROT)+z*sin(ROT),-x*sin(ROT)+z*cos(ROT)], UX=(u,v)=>[u*cos(ROT)-v*sin(ROT),u*sin(ROT)+v*cos(ROT)];
  const rad=(x,z)=>hypot(x,z)/edge(atan2(z,x));
  const base=document.createElement('canvas'); base.width=base.height=TX; {
    const g=base.getContext('2d'), im=g.createImageData(TX,TX), D=im.data, col=(s)=>[1,3,5].map(i=>parseInt(s.substr(i,2),16));
    const gr=TH.grass.map(col), sd=TH.sand.map(col), rk=[col('#a39a8d'),col('#857c74')], cliff=TH.cliff.map(col);
    const hs=new Float32Array((TX+1)*(TX+1)); for(let j=0;j<=TX;j+=1)for(let i=0;i<=TX;i+=1)hs[j*(TX+1)+i]=height((i/TX-.5)*SZ,(j/TX-.5)*SZ);
    for(let j=0;j<TX;j++)for(let i=0;i<TX;i++){const x=(i/TX-.5)*SZ,z=(j/TX-.5)*SZ,k=j*(TX+1)+i,h=hs[k],sl=hypot(hs[k+1]-h,hs[k+TX+1]-h)*TX/SZ,n=noise(x*1.3+9,z*1.3),n2=noise(x*7,z*7);let c;
      const lerp=(a,b,t)=>[0,1,2].map(q=>mix(a[q],b[q],t));
      if(h<.4)c=lerp(sd[0],sd[1],ss(.25,-.3,h)*.8+n2*.18); else {c=lerp(lerp(gr[0],gr[1],ss(.45,.75,n)),gr[2],ss(.5,.2,n)*.7+n2*.12);}
      let mt=null,mm=9;for(const q of TH.mts){const d=hypot(x-q[0],z-q[1])/q[2];if(d<mm){mm=d;mt=q}}
      if(sl>.75&&h>.1&&mm>1.02)c=lerp(c,lerp(cliff[0],cliff[1],floor(h*7)%2*.6+n2*.3),ss(.75,1.2,sl));
      if(mt&&mm<1.03){const H=mt[3],q=ss(.95,1.3,h);
        if(mt[4]=='rock')c=lerp(c,h>H*.8+.45+n2*.35?[250,250,252]:lerp(rk[0],rk[1],n2),q);
        else if(mt[4]=='fuji')c=lerp(c,h>H*.56+.7+n*.7?[252,252,255]:lerp([112,134,160],[88,108,138],n2),ss(1.2,1.9,h+n2*.3));
        else if(mt[4]=='choco')c=lerp(c,h>H*.8+.5+n2*.4?[255,247,240]:floor(h*5)%2?[122,74,46]:[152,98,62],q);
        else if(mt[4]=='mesa')c=lerp(c,sl>.6?[[205,112,70],[230,150,92],[178,86,56],[218,128,78]][floor(h*5)%4]:[232,160,98],q);
        else{const v=noise(x*2.2+h*1.6,z*2.2),a=atan2(z-mt[1],x-mt[0]),fl=min(...[1.05,2.35,-.5,3.9].map(k=>abs(wrap(a-k-.22*sin(h*1.8+k*3)))*mm*mt[2]));
          c=mm<.135?[255,176,64]:fl<.15+.1*n2&&mm<.86?[255,112,30]:fl<.32&&mm<.88?[120,44,30]:lerp([70,62,66],[46,41,45],v+n2*.3)}}
      if(TH.ice){const d=hypot(x-TH.lake[0],z-TH.lake[1])+.5*noise(x*.8+3,z*.8);if(d<TH.lake[2]+.12){const k=noise(x*1.1,z*3.4)*.7+n2*.2;c=lerp([150,210,236],[208,238,249],k);if(abs(noise(x*2.1+5,z*2.1)-.5)<.012)c=[236,250,255]}}
      if(TH.oasis){const d=hypot(x-TH.lake[0],z-TH.lake[1]);if(h>.05)c=lerp([126,176,82],c,ss(2.0,3.3,d+n*.8))}
      D[(j*TX+i)*4]=c[0];D[(j*TX+i)*4+1]=c[1];D[(j*TX+i)*4+2]=c[2];D[(j*TX+i)*4+3]=255}
    g.putImageData(im,0,0)}
  const PX=v=>(v/SZ+.5)*TX, S=TX/SZ, CLEAR=[];
  if(TH.hill)CLEAR.push([...TH.hill,3.75*(TH.hr||1)]);TH.mts.forEach(m=>CLEAR.push([m[0],m[1],m[2]+.4]));if(TH.at)CLEAR.push([TH.at[0],TH.at[1],TH.at[4]]);if(TH.lake)CLEAR.push([TH.lake[0],TH.lake[1],TH.lake[2]+.62]);TH.marks.forEach(m=>m[6]&&CLEAR.push([m[1],m[2],m[6]]));if(TH.wheel)CLEAR.push([...TH.wheel,1.45]);
  const onTown=(x,z)=>rad(x,z)<.745&&CLEAR.every(c=>hypot(x-c[0],z-c[1])>c[2])&&riv(x,z)>1.2&&!(TH.av!=null&&abs(x-TH.av)<.62);
  // 街の区画。並び方で島の表情が変わる
  let plots=[]; const CC=TH.c, ok=(x,z)=>onTown(x,z)&&rad(x,z)<=.72&&height(x,z)>=.5;
  if(TH.lay=='grid'){for(let a=-9;a<=9;a++)for(let b=-9;b<=9;b++){const [x,z]=UX(a*SP,b*SP);if(ok(x,z))plots.push({x,z,r:-ROT,k:hypot(x-CC[0],z-CC[1])+R()*1.5})}}
  else if(TH.lay=='ring'){for(let j=0;j<7;j++){const r=TH.r0+j*1.28,n=floor(TAU*r/1.26);for(let i=0;i<n;i++){const a=i/n*TAU+j*.31,x=CC[0]+cos(a)*r,z=CC[1]+sin(a)*r;if(ok(x,z))plots.push({x,z,r:-a+PI/2,j,k:(TH.a0!=null?abs(wrap(a-TH.a0))*r*.62+j*.9:r-TH.r0+max(0,-sin(a))*1.2)+R()*1.4})}}}
  else for(let i=0;i<2600;i++){const a=R()*TAU,q=pow(R(),.5)*.72*edge(a),x=cos(a)*q,z=sin(a)*q;if(ok(x,z)&&plots.every(p=>hypot(p.x-x,p.z-z)>1.13))plots.push({x,z,r:R()*TAU,k:hypot(x-CC[0],z-CC[1])+R()*1.6})}
  plots.sort((p,q)=>p.k-q.k); const NP=plots.length, NF=NP/118, KN=[[0,.42],[1,.7],[4*NF,1.5],[18*NF,4],[42*NF,10],[72*NF,20],[94*NF,30],[NP,62]];
  const birth=i=>{for(let k=1;k<KN.length;k++)if(i<=KN[k][0])return mix(KN[k-1][1],KN[k][1],(i-KN[k-1][0])/(KN[k][0]-KN[k-1][0]));return 62};
  const RAIL=a=>{const e=edge(a)*.8;return[cos(a)*e,sin(a)*e]};
  const groundCache={}; function ground(k){ // 0自然 1土の道 2石畳 3舗装+線路
    if(groundCache[k])return groundCache[k]; const c=document.createElement('canvas');c.width=c.height=TX;const g=c.getContext('2d');g.drawImage(base,0,0);
    if(k){const lim=[0,4.6,7.2,9.6][k],o=document.createElement('canvas');o.width=o.height=TX;const q=o.getContext('2d');q.lineCap='round';
      const near=plots.map((p,i)=>{let n=null,d=1e9;for(let j=0;j<i;j++){const e=hypot(p.x-plots[j].x,p.z-plots[j].z);if(e<d){d=e;n=plots[j]}}return n}), lv=[0,4,11,60][k];
      const pass=(w,st)=>{q.strokeStyle=st;q.lineWidth=w*S;q.beginPath();
        if(TH.lay=='grid')for(let a=-9;a<9;a++)for(let b=-9;b<9;b++)for(const [du,dv] of[[1,0],[0,1]]){const p=UX((a+.5)*SP,(b+.5)*SP),e=UX((a+.5+du)*SP,(b+.5+dv)*SP);
          if(onTown(...p)&&onTown(...e)&&hypot(p[0]-CC[0],p[1]-CC[1])<lim&&(k>1||hash(a+du*3,b)>.25)){q.moveTo(PX(p[0]),PX(p[1]));q.lineTo(PX(e[0]),PX(e[1]))}}
        else if(TH.lay=='ring'){for(let j=0;j<7;j++){const r=TH.r0+(j+.5)*1.28;for(let i=0;i<180;i++){const a=i/180*TAU,b=(i+1)/180*TAU,p=[CC[0]+cos(a)*r,CC[1]+sin(a)*r],e=[CC[0]+cos(b)*r,CC[1]+sin(b)*r];if(onTown(...p)&&onTown(...e)&&plots.some((o,ix)=>birth(ix)<lv&&hypot(o.x-p[0],o.z-p[1])<1.3)){q.moveTo(PX(p[0]),PX(p[1]));q.lineTo(PX(e[0]),PX(e[1]))}}}
          for(let i=0;i<10;i++){const a=i/10*TAU+.16;for(let r=TH.r0-.6;r<10;r+=.2){const p=[CC[0]+cos(a)*r,CC[1]+sin(a)*r],e=[CC[0]+cos(a)*(r+.2),CC[1]+sin(a)*(r+.2)];if(onTown(...p)&&onTown(...e)&&plots.some((o,ix)=>birth(ix)<lv&&hypot(o.x-p[0],o.z-p[1])<1.3)){q.moveTo(PX(p[0]),PX(p[1]));q.lineTo(PX(e[0]),PX(e[1]))}}}}
        else plots.forEach((p,i)=>{const n=near[i];if(n&&birth(i)<lv){q.moveTo(PX(p.x),PX(p.z));q.quadraticCurveTo(PX((p.x+n.x)/2+.25*sin(i)),PX((p.z+n.z)/2+.25*cos(i)),PX(n.x),PX(n.z))}});
        if(TH.av!=null&&k>1){q.moveTo(PX(TH.av),PX(-.6));q.lineTo(PX(TH.av),PX(8.2))}
        q.stroke()}, RC=TH.road;
      if(k==1)pass(.3,RC[0]);if(k==2){pass(.42,RC[1]);pass(.32,RC[2])}if(k==3){pass(.46,RC[3]);pass(.3,RC[4])}
      if(k==3&&TH.fin=='rocket'){q.setLineDash([3,5]);pass(.03,'#fff3c4');q.setLineDash([])}if(k==3&&TH.rail){q.beginPath();for(let i=0;i<=200;i++){const p=RAIL(i/200*TAU);q.lineTo(PX(p[0]),PX(p[1]))}q.strokeStyle='#a68f74';q.lineWidth=.5*S;q.stroke();q.strokeStyle='#6a5442';q.lineWidth=.36*S;q.setLineDash([3,5]);q.lineCap='butt';q.stroke();q.setLineDash([]);
        q.strokeStyle='#e4e8ea';q.lineWidth=.23*S;q.stroke();q.strokeStyle='#9c8468';q.lineWidth=.17*S;q.stroke()}
      g.drawImage(o,0,0)}
    const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=8;return groundCache[k]=t}
  const tm=new T.MeshStandardMaterial({map:ground(0),roughness:.95});
  tm.onBeforeCompile=s=>{s.uniforms.uB=U.burn;s.vertexShader='varying vec3 vP;\n'+s.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvP=position;');
    s.fragmentShader='uniform float uB;varying vec3 vP;float h2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);}\n'+s.fragmentShader
     .replace('#include <map_fragment>','#include <map_fragment>\nfloat bn=n2(vP.xz*1.2)*.6+n2(vP.xz*3.7)*.4;float bk=uB*smoothstep(1.25,.75,length(vP.xz)/10.+bn*.35);diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.035,.03,.035)+bn*.05,bk);')
     .replace('#include <emissivemap_fragment>','#include <emissivemap_fragment>\ntotalEmissiveRadiance+=vec3(1.,.24,.03)*bk*smoothstep(.09,.0,abs(bn-.5))*3.2;');}; const terr=new T.Mesh(tg,tm); terr.receiveShadow=terr.castShadow=true; isle.add(terr);

  // ---- 海
  {const n=256,d=new Float32Array(n*n);for(let j=0;j<n;j++)for(let i=0;i<n;i++)d[j*n+i]=height(((i+.5)/n-.5)*SZ,((j+.5)/n-.5)*SZ);const t=new T.DataTexture(T.DataUtils?Uint16Array.from(d,v=>T.DataUtils.toHalfFloat(v)):d,n,n,T.RedFormat,T.HalfFloatType);t.minFilter=t.magFilter=T.LinearFilter;t.needsUpdate=true;U.hmap.value=t}
  const wg=new T.BufferGeometry(); {const RN=110,A=128,p=[],ix=[];for(let i=0;i<=RN;i++){const r=i<80?i*.42:33.6+pow((i-80)/30,3)*600;for(let a=0;a<=A;a++)p.push(cos(a/A*TAU)*r,0,sin(a/A*TAU)*r)}for(let i=0;i<RN;i++)for(let a=0;a<A;a++){const q=i*(A+1)+a;ix.push(q,q+1,q+A+1,q+1,q+A+2,q+A+1)}wg.setAttribute('position',new T.Float32BufferAttribute(p,3));wg.setIndex(ix)}
  const wm=new T.ShaderMaterial({uniforms:U,transparent:true,vertexShader:`uniform float t;uniform vec4 ring;varying vec3 w;varying float rg;
   void main(){vec3 p=position;float d=length(p.xz-ring.xy);float a=exp(-pow((d-ring.z)/1.5,2.))*ring.w;rg=a;p.y+=a*1.5+.05*sin(p.x*.7+t*1.1)+.05*sin(p.z*.9-t*.9);w=p;gl_Position=projectionMatrix*viewMatrix*vec4(p,1.);}`,
   fragmentShader:`uniform float t,night,sink,flash;uniform vec3 sunD,deep,shal,top,hor;uniform sampler2D hmap;uniform vec4 blob;varying vec3 w;varying float rg;
   float h2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
   float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);}
   void main(){vec2 uv=w.xz/${SZ}.+.5;float bed=-3.2;vec2 q=abs(uv-.5);if(max(q.x,q.y)<.495)bed=texture2D(hmap,uv).r;
    float d=-(bed+sink);float far=length(cameraPosition-w);
    vec2 a=w.xz*1.1+vec2(t*.32,t*.18),b=w.xz*2.3-vec2(t*.25,-t*.35);float e=.12;
    #define H(o) (n2(a+o)*.65+n2(b+o*2.)*.35)
    vec3 N=normalize(vec3(-(H(vec2(e,0.))-H(vec2(-e,0.)))*.55,1.,-(H(vec2(0.,e))-H(vec2(0.,-e)))*.55));
    vec3 V=normalize(cameraPosition-w);float sh=smoothstep(2.9,.05,d);
    vec3 c=mix(deep,shal,sh*sh*.95);c=mix(c,shal,.10*smoothstep(.35,.9,n2(w.xz*vec2(.12,.34)+t*.04)));
    float fr=pow(1.-max(dot(N,V),0.),4.);c=mix(c,mix(hor,top,.35),fr*.65);
    vec3 Hf=normalize(V+sunD);float sp=pow(max(dot(N,Hf),0.),420.);c+=mix(vec3(1.,.95,.8),vec3(.5,.65,1.),night)*smoothstep(.45,.95,sp)*(.6-.35*night);
    float wob=n2(w.xz*1.7+t*.3)*.5+n2(w.xz*4.-t*.2)*.25;
    float l1=smoothstep(.15,.06,abs(d-.12-.1*sin(t*.9+w.x*.4)-wob*.16));float l2=smoothstep(.09,.02,abs(d-.75-.14*sin(t*.7+w.z*.5)-wob*.55))*.55;
    float foam=clamp(l1+l2*step(.32,wob),0.,1.)*step(-.3,d);foam=max(foam,smoothstep(.25,.7,rg+wob*.35-.1)*min(1.,rg*3.));
    c=mix(c,mix(vec3(1.),vec3(.42,.58,.78),night),foam*.92);
    float bl=smoothstep(blob.z,blob.z*.35,length(w.xz-blob.xy))*blob.w;c*=1.-.55*bl;
    c+=vec3(1.,.42,.1)*flash*.55*exp(-length(w.xz)*.085)*(.25+.75*max(N.x+N.z+.4,0.));c=mix(c,hor,smoothstep(90.,420.,far));
    float al=mix(.55,1.,smoothstep(0.,1.7,d));gl_FragColor=vec4(c,max(al,foam));
    #include <tonemapping_fragment>
    #include <colorspace_fragment>
   }`}); const sea=new T.Mesh(wg,wm); sea.renderOrder=2; sea.frustumCulled=false; scene.add(sea);
  const skyM=new T.ShaderMaterial({uniforms:U,side:T.BackSide,depthWrite:false,vertexShader:'varying vec3 d;void main(){d=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
   fragmentShader:`uniform vec3 top,hor,sunD;uniform float night;varying vec3 d;float h(vec2 p){return fract(sin(dot(p,vec2(12.98,78.23)))*43758.54);}
   void main(){vec3 n=normalize(d);vec3 c=mix(hor,top,smoothstep(-.01,.17,n.y));vec2 g=n.xz/(n.y+.35)*60.;vec2 i=floor(g);float s=step(.965,h(i))*smoothstep(.35,.0,length(fract(g)-.5))*smoothstep(.5,1.,night)*step(.0,n.y);c+=s*.8;gl_FragColor=vec4(c,1.);
    #include <tonemapping_fragment>
    #include <colorspace_fragment>
   }`}); const sky=new T.Mesh(new T.SphereGeometry(500,32,24),skyM); scene.add(sky);

  // ---- 何がいつ建つか
  const items=[]; const put=(k,x,z,rot,s,b,d=1e9,y=null)=>items.push({k,x,z,y:y??height(x,z)-.02,r:rot,s,b,d,v:0,vel:0,fx:null});
  const pick=a=>a[floor(R()*a.length)];
  const taken=[]; plots.forEach((p,i0)=>{const i=i0/NF,b=birth(i0),q=()=>p.r+(TH.lay=='ring'?0:floor(R()*4)*PI/2), farm=i0>4&&i0%4==1&&i<64; taken.push([p.x,p.z,b]); let seg=[];
    if(farm){seg.push([TH.farm,i<26?1+i*.05:b,30+i*.2],[pick(TH.mid),30+i*.2,1e9])}
    else{ if(b<4.4)seg.push([TH.hut,b,3.4+i*.16]); const h0=max(b,3.4+i*.16),t0=max(h0+1,13+i*.22),m0=max(t0+2,33+i*.26),s0=48+i*.55;
      const city=i<74,tall=i<34; seg.push([pick(TH.houses),h0,i<100?t0:1e9]); if(i<100)seg.push([pick(TH.town),t0,city?m0:1e9]); if(city)seg.push([pick(TH.mid),m0,tall?s0:1e9]); if(tall)seg.push([TH.tall[i0%TH.tall.length],s0,1e9,1]);}
    seg.forEach(([k,f,t,tl])=>{if(t>f)put(k,p.x,p.z,k==TH.farm?p.r:q(),tl?(TH.ts||1)*(.86+R()*.34)*(1.08-i*.007):k==TH.farm?1:.95+R()*.12,f,t)})});
  const FR=TH.lake?[TH.lake[0]+.3,TH.lake[1]+TH.lake[2]+1.0]:TH.mts[0][4]=='lava'?[.4,5.0]:TH.hr?[.5,4.3]:[.9,3.0], WH=TH.wheel, ML=TH.mill;
  put('fire',...FR,0,1.25,1/6,1.6); const CR=TH.at||[...TH.hill,.15,TH.hr?1.0:1.12]; put(TH.crown,CR[0],CR[1],CR[2],CR[3],20);
  const keep=[[CR[0],CR[1],TH.at?TH.at[4]-.5:2.0*(TH.hr||1),19.8],[...FR,.6,.15]];
  for(const [k,x,z,ro,sc,b,cr,y] of TH.marks){put(k,x,z,ro,sc,b,1e9,y??(k=='bridge'?.42:null));keep.push([x,z,(cr||1)*.9,b-.2])}
  if(TH.lh){const a=.62,q=edge(a)*.9;put('lighthouse',cos(a)*q,sin(a)*q,.4,1.25,10);keep.push([cos(a)*q,sin(a)*q,.8,9.9])}
  for(const [a,b] of[[1.95,4.5],[1.25,11]]){const q=edge(a)*.93;put('pier',cos(a)*q,sin(a)*q,-a+PI/2+PI,1.1,b,1e9,.08);keep.push([cos(a)*q,sin(a)*q,.8,b-.1])}
  if(WH){put('wheelbase',...WH,.25,1.15,52);keep.push([WH[0],WH[1],1.5,51.5],[WH[0]+.5,WH[1]+1.5,1.3,51.5],[WH[0]-.9,WH[1]+1.7,1,51.5])}
  if(ML){put('windmill',...ML,.6,1.35,6);keep.push([...ML,.6,5.9])}
  // 木・岩
  for(let i=0;i<1500;i++){const a=R()*TAU,q=pow(R(),.5)*.97,e=edge(a)*q,x=cos(a)*e,z=sin(a)*e,h=height(x,z);if(h<.2||items.some(o=>o.tr&&hypot(o.x-x,o.z-z)<(h<.4?.95:.62)))continue;
    let mm=9;for(const q of TH.mts)mm=min(mm,hypot(x-q[0],z-q[1])/q[2]); const lk=TH.lake?hypot(x-TH.lake[0],z-TH.lake[1]):99; if(TH.ice&&lk<TH.lake[2]+.3)continue; if(TH.river&&riv(x,z)<.75)continue; if(mm<.95&&(TH.mts[0][4]=='mesa'||TH.mts[0][4]=='lava'))continue;
    const FL=TH.flora;let k=h<.42?(R()<.5?FL[0]:R()<.35?FL[1]:0):mm<1.12?(h<1.9?FL[4]:0):R()<.52?FL[2]:R()<.45?FL[3]:R()<.12?FL[0]:FL[4]; if(TH.oasis&&lk<3.4)k=R()<.75?'palm':'bush'; else if(!k||(TH.thin&&h>.42&&R()<TH.thin))continue;
    if(TH.rail&&abs(q-.8)<.035&&R()<.8)k=TH.snow||TH.fin=='airship'?'rock':FL[3];
    let d=1e9; for(const t of taken)if(hypot(t[0]-x,t[1]-z)<.86)d=min(d,max(.05,t[2]-.02)); for(const [cx,cz,r,t] of keep)if(hypot(cx-x,cz-z)<r)d=min(d,t);
    if(TH.rail&&abs(q-.8)<.03)d=min(d,29); if(TH.av!=null&&abs(x-TH.av)<.6&&z>-.8)d=min(d,9); put(k,x,z,R()*TAU,(k=='palm'?1.05:.85)+R()*.45,-1,d); items.at(-1).tr=1}
  const by={}; items.forEach(o=>(by[o.k]??=[]).push(o)); const inst={}, O=new T.Object3D();
  for(const k in by){const m=new T.InstancedMesh(GEO[k],kit,by[k].length);m.castShadow=m.receiveShadow=true;m.frustumCulled=false;isle.add(m);inst[k]=m;const TI=(TH.tint&&TH.tint[k])||{adobe_a:['#fff','#ffd2a8','#fff0d8','#f7c0a0'],adobe_b:['#fff','#ffd9b0','#e6f3ee','#ffc4a4'],house_a:['#fff','#ffe9c9','#ffd9d0','#dff3ff'],house_b:['#fff','#ffe2b8','#e4f4dc'],house_c:['#fff','#ffe6ef','#fff3c9'],house_d:['#fff','#ffd9c4','#e9f0ff'],midrise:['#ffffff','#ffd2b8','#bfe3ea','#ffe9a8','#d6ecc6'],midrise_b:['#fff','#ffd7a6','#ffc6c0'],tree:['#fff','#e6ffc8','#c9f0d0','#fff3b0'],bush:['#fff','#e6ffc8'],pine:['#fff','#d8ffe6']}[k]||['#fff'];by[k].forEach((o,i)=>{o.i=i;o.dirty=1;m.setColorAt(i,new T.Color(TI[floor(R()*TI.length)]))})}
  // 夜のにじむ灯り
  const spr=(()=>{const c=document.createElement('canvas');c.width=c.height=64;const g=c.getContext('2d'),r=g.createRadialGradient(32,32,0,32,32,32);r.addColorStop(0,'rgba(255,205,130,.9)');r.addColorStop(.3,'rgba(255,165,80,.28)');r.addColorStop(1,'rgba(255,140,60,0)');g.fillStyle=r;g.fillRect(0,0,64,64);return new T.CanvasTexture(c)})();
  const lp=[...items.filter(o=>!o.tr&&o.k!='field'&&o.k!='pad')], lg=new T.BufferGeometry(); lg.setAttribute('position',new T.Float32BufferAttribute(lp.flatMap(o=>[o.x,o.y+.45+(TH.tall.includes(o.k)?.7:0),o.z]),3)); const lc=new Float32Array(lp.length*3); lg.setAttribute('color',new T.BufferAttribute(lc,3));
  const lmat=new T.PointsMaterial({map:spr,size:2.6,vertexColors:true,transparent:true,blending:T.AdditiveBlending,depthWrite:false,depthTest:false}); const lamps=new T.Points(lg,lmat); lamps.renderOrder=3; isle.add(lamps);
  // 動くもの
  const sails=one('sails'), wheel=one('wheel'), wa=new T.Group(); isle.add(wa); wa.add(wheel);
  if(ML){sails.position.set(ML[0]+sin(.6)*.42,height(...ML)+1.36,ML[1]+.45*cos(.6)*1.1);sails.rotation.y=.6;sails.scale.setScalar(1.35)}
  if(WH){wa.position.set(WH[0],height(...WH)+1.35*1.15,WH[1]);wa.rotation.y=.25;wa.scale.setScalar(1.15)}
  const RK=TH.fin=='rocket', rocket=one('rocket'), pady=height(6.7,1.7)+.32; const train=TH.rail?[one('loco'),one('wagon'),one('wagon'),one('wagon')]:[];
  const ships0=TH.fin=='airship'?[0,1,2].map(i=>{const m=one('airship',scene);m.userData={i,r:8.5+i*2.6,y:8.4+i*1.5,w:.075-.012*i};m.scale.setScalar(1.25-.12*i);return m}):[];
  const boats=[...Array(5)].map((_,i)=>{const m=one('boat',scene);m.scale.setScalar(1.25);m.userData={r:13.2+i*1.15,a:i*1.7,w:.035+.01*(i%3),h:4.5+i*2.5};return m}); const ships=[0,1].slice(0,TH.ships).map(i=>{const m=one('ship',scene);m.scale.setScalar(1.35);m.userData={r:15.8+i*3,a:1.4+i*3,w:-.022,h:11+i*14};return m});
  const cloudM=new T.MeshStandardMaterial({color:'#fff',roughness:1,emissive:'#fff',emissiveIntensity:.12}); const clouds=[[-21,15,-24,2.3],[17,19,-36,3.0],[2,25,-52,4.2],[-34,24,-60,5],[33,12,-16,2.0],[-24,12,4,1.3]].map(([x,y,z,s])=>{const m=new T.Mesh(GEO.cloud,cloudM);m.position.set(x,y,z);m.scale.setScalar(s);m.userData.x=x;scene.add(m);return m});
  const LV=TH.mts[0], CRY=height(LV[0],LV[1])+.1; const extra=[]; if(TH.hut=='tent')[[-9,8,5,1.5],[10,10.5,-6,1.9],[-3,13,-12,2.1]].forEach(([x,y,z,s],i)=>{const m=one('balloon',scene);m.position.set(x,y,z);m.scale.setScalar(s);m.userData={y,i,h:20};extra.push(m)});
  if(TH.snow)for(let i=0;i<11;i++){const m=one('floe',scene),a=i*2.4,q=13.4+(i%4)*2.3;m.position.set(cos(a)*q,0,sin(a)*q);m.scale.setScalar(.6+(i%3)*.35);m.rotation.y=i;m.userData={y:0,i,h:-1};extra.push(m)}
  // 飾り: どの島でも同じ場所に置ける（海・浜・空）
  const shore=(a,q=.93)=>{const e=edge(a)*q,x=cos(a)*e,z=sin(a)*e;return[x,height(x,z),z]}, DS={duck:[[5.2,0,13.6],-.5,1.25,.12],whale:[[-13.8,0,5.5],.6,1.05,.18],snowman:[shore(2.55),.2,1.15,0],moai:[shore(.98),.3,1.25,0],parasol:[shore(2.2),.2,1.1,0],ufo:[[6.5,8.6,3.5],0,1.1,.5],rainbow:[[-1,-.6,-14.5],.25,1.9,0],balloon:[[-9.5,8.8,4],0,1.5,.5],flag:[shore(1.62),-.1,1.15,0]}, decos={};
  const makeFlag=()=>{const g=new T.Group(),M=c=>new T.MeshStandardMaterial({color:c,roughness:.8,side:T.DoubleSide}),add=(geo,m,x,y,z)=>{const q=new T.Mesh(geo,m);q.position.set(x,y,z);q.castShadow=true;g.add(q);return q},wood=M('#8a6a48');
    for(const [x,c] of [[-.62,'#d2201a'],[.62,'#ffffff']]){add(new T.CylinderGeometry(.035,.045,2.5,8),wood,x,1.25,0);add(new T.BoxGeometry(.52,.05,.05),wood,x+.24,2.42,0);add(new T.SphereGeometry(.07,12,8),M('#ffcf4a'),x,2.54,0);const f=new T.PlaneGeometry(.46,1.7,4,10),P=f.attributes.position;for(let i=0;i<P.count;i++)P.setZ(i,.05*sin(P.getY(i)*4+P.getX(i)*3));f.computeVertexNormals();add(f,M(c),x+.27,1.54,0);add(new T.BoxGeometry(.46,.16,.06),M(c=='#ffffff'?'#d2201a':'#ffffff'),x+.27,.98,0)}
    scene.add(g);return g};
  const setDeco=l=>{for(const k in DS){const on=l.includes(k);if(on&&!decos[k]){const [p,r,s,b]=DS[k],m=k=='flag'?makeFlag():one(k,scene);m.position.set(...p);m.rotation.y=r;m.scale.setScalar(s);m.castShadow=k!='rainbow';m.userData={y:p[1],b,r,land:!b&&k!='rainbow'};decos[k]=m}if(decos[k])decos[k].visible=on}};
  // 粒（煙・しぶき・炎）
  const PN=420, pm=new T.InstancedMesh(new T.IcosahedronGeometry(1,1),new T.MeshStandardMaterial({roughness:.9,emissive:'#fff',emissiveIntensity:.13}),PN); pm.frustumCulled=false; scene.add(pm); const ps=[...Array(PN)].map(()=>({l:0})); let pi=0; const tc=new T.Color();
  const puff=(x,y,z,vx,vy,vz,s,l,c,g=0,gr=0)=>{const p=ps[pi=(pi+1)%PN];Object.assign(p,{x,y,z,vx,vy,vz,s,l,L:l,g,gr});pm.setColorAt(pi,tc.set(c));pm.instanceColor.needsUpdate=true}; for(let i=0;i<PN;i++)pm.setColorAt(i,tc.set('#fff'));
  // 光る粒（火・火花・花火）と破片
  const FN=620, fm=new T.InstancedMesh(new T.IcosahedronGeometry(1,3),new T.ShaderMaterial({transparent:true,depthWrite:false,vertexShader:'varying vec3 vC,vN,vV,vL;varying float vS;void main(){vC=instanceColor;vL=position*1.7+instanceMatrix[3].xyz*.35;vS=length(instanceMatrix[0].xyz);vec4 m=modelViewMatrix*instanceMatrix*vec4(position,1.);vN=normalize(mat3(modelViewMatrix)*mat3(instanceMatrix)*position);vV=normalize(-m.xyz);gl_Position=projectionMatrix*m;}',fragmentShader:'varying vec3 vC,vN,vV,vL;varying float vS;float h(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5);}float n(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z);}void main(){float d=max(dot(normalize(vN),vV),0.);float q=n(vL*1.6)*.65+n(vL*4.)*.35;float big=smoothstep(.2,.4,vS);float a=mix(1.,smoothstep(.12,.72,d+(q-.5)*.55),big);vec3 c=vC*mix(1.,.55+q*1.0+.25*vN.y,big);gl_FragColor=vec4(c,a*mix(1.,.93,big));\n#include <tonemapping_fragment>\n#include <colorspace_fragment>\n}'}),FN); fm.frustumCulled=false; fm.renderOrder=4; scene.add(fm); const fs=[...Array(FN)].map(()=>({l:-1})); let fi=0; for(let i=0;i<FN;i++)fm.setColorAt(i,tc.set('#fff'));
  const FIRE=[[0,new T.Color(6,4.6,2.4)],[.16,new T.Color(4.2,1.75,.3)],[.42,new T.Color(1.3,.28,.05)],[.62,new T.Color(.1,.075,.075)],[1,new T.Color(.055,.05,.06)]];
  const spark=(x,y,z,vx,vy,vz,s,l,o={})=>{const p=fs[fi=(fi+1)%FN];Object.assign(p,{x,y,z,vx,vy,vz,s,l,L:l,g:0,gr:0,dr:0,c:null},o)};
  const DN=240, dm=new T.InstancedMesh(new T.BoxGeometry(1,.7,.8),new T.MeshStandardMaterial({roughness:.9}),DN); dm.frustumCulled=false; dm.castShadow=true; scene.add(dm); const ds=[...Array(DN)].map(()=>({l:-1})); ['#fff8ea','#e2503c','#8f8c88','#d98764','#4d6076','#ffc93c'].forEach((c,j)=>{for(let i=j;i<DN;i+=6)dm.setColorAt(i,tc.set(c))}); let di=0;
  const lit=new T.PointLight('#ff9a3c',0,60,1.4); lit.position.set(0,5,1); scene.add(lit);
  function blast(x,z,k){const y=isle.position.y+height(x,z);for(let i=0;i<16*k;i++){const a=random()*TAU,u=random(),v=(2.5+random()*6)*k;spark(x,y+.3,z,cos(a)*v*(1-u*.5),(2+random()*7)*k,sin(a)*v*(1-u*.5),(.3+random()*.55)*k,.9+random()*1.1,{gr:1.1*k,dr:2.6,c:'fire'})}
    for(let i=0;i<9;i++){const a=random()*TAU,v=8+random()*11;spark(x,y+.4,z,cos(a)*v,7+random()*13,sin(a)*v,.07+random()*.07,.8+random()*.7,{g:20,c:new T.Color(6,3,.7)})}
    for(let i=0;i<9*k;i++){const a=random()*TAU,v=3+random()*8;ds[di=(di+1)%DN]={x,y:y+.5,z,vx:cos(a)*v,vy:7+random()*13,vz:sin(a)*v,s:.14+random()*.3,l:2,r:random()*6,w:(random()-.5)*20}}
    U.flash.value=min(1.6,U.flash.value+.8*k);st.shake=max(st.shake,.62*k)}
  function firework(){const x=(random()-.5)*17,z=(random()-.5)*12,y=9+random()*7,c=new T.Color().setHSL(random(),.95,.55).multiplyScalar(3.4);for(let i=0;i<60;i++){const u=random()*2-1,b=random()*TAU,q=pow(1-u*u,.5),v=6.6;spark(x,y,z,cos(b)*q*v,u*v,sin(b)*q*v,.2,1.3+random()*.5,{g:2.6,dr:1.1,c})}}
  const HT=new T.Vector3(.4,.8,1.2); O.scale.setScalar(0);O.updateMatrix();for(const m of [pm,fm,dm])for(let i=0;i<m.count;i++)m.setMatrixAt(i,O.matrix);

  // ---- 状態
  const st={h:0,from:0,to:0,dur:0,t:0,mood:null,shake:0,poke:null,tease:0,speed:1};
  const cur={}; const V=a=>new T.Vector3(...a).normalize(); const target={};
  const load=(o,m)=>{for(const k in m)o[k]=k=='sun'?V(m[k]):typeof m[k]=='string'?new T.Color(m[k]):m[k]}; const mood=n=>n=='storm'||n=='night'?MOODS[n]:{...MOODS[n],...TH.sea}; load(cur,mood('morning'));load(target,mood('morning'));
  const view={az:.5,el:.27,dist:80,ty:1,off:0}, vt={...view}; let W=1,HH=1, spin=.05, drag=0;
  const VIEWS={title:{el:.25,dist:88,off:.12},home:{el:.5,dist:89,off:.015},timer:{el:.4,dist:92,off:.02},done:{el:.46,dist:92,off:-.1},doom:{el:.36,dist:98,off:.03}};
  const rt=new T.WebGLRenderTarget(4,4,{type:T.HalfFloatType,samples:4}), comp=new EffectComposer(ren,rt), bloom=new UnrealBloomPass(new T.Vector2(4,4),.35,.55,1); comp.addPass(new RenderPass(scene,cam));comp.addPass(bloom);comp.addPass(new OutputPass()); let PR=min(devicePixelRatio||1,2), useB=true, slow=0;
  function resize(){const r=canvas.parentElement.getBoundingClientRect();W=r.width;HH=r.height;ren.setPixelRatio(PR);ren.setSize(W,HH,false);comp.setPixelRatio(PR);comp.setSize(W,HH);cam.aspect=W/HH;cam.updateProjectionMatrix()} const ro=new ResizeObserver(resize);ro.observe(canvas.parentElement); resize();
  const later=[]; const at=(s,f)=>later.push({t:s,f});
  let gk=0, launch=-1, nextLaunch=6;
  function frame(dt){
    U.t.value+=dt; const t=U.t.value; for(let i=later.length;i--;){later[i].t-=dt;if(later[i].t<=0){const f=later.splice(i,1)[0].f;f()}}
    if(st.t<st.dur){st.t=min(st.dur,st.t+dt);const k=st.t/st.dur;st.h=st.ease=='log'?(Math.exp(k*Math.log(1+st.to*6))-1)/6:mix(st.from,st.to,k)}
    const h=st.h, k=1-Math.exp(-dt*2.6);
    for(const q in target){if(q=='sun')cur.sun.lerp(target.sun,k).normalize();else if(typeof target[q]=='number')cur[q]+=(target[q]-cur[q])*k;else cur[q].lerp(target[q],k)}
    sun.color.copy(cur.sc);sun.intensity=cur.si;hemi.color.copy(cur.hs);hemi.groundColor.copy(cur.hg);hemi.intensity=cur.hi;sun.position.copy(cur.sun).multiplyScalar(60);U.sunD.value.copy(cur.sun);U.deep.value.copy(cur.deep);U.shal.value.copy(cur.shal);U.top.value.copy(cur.top);U.hor.value.copy(cur.hor);U.night.value=cur.night;UG.value=max(cur.night,TH.glow||0);ren.toneMappingExposure=cur.exp;lmat.opacity=cur.night*.62;cloudM.color.set('#ffffff').multiplyScalar(1-.5*cur.night);cloudM.emissiveIntensity=.12*(1-cur.night);
    const g=h<1?0:h<11?1:h<29.5?2:3; if(g!=gk){gk=g;tm.map=ground(g)}
    // 建物が弾んで現れる
    const touched=new Set(); for(const o of items){const a=o.fx?o.v:o.b<=h&&h<o.d?1:0; if(o.fx){const f=o.fx;f.y+=f.vy*dt;f.vy-=26*dt;f.x+=f.vx*dt;f.z+=f.vz*dt;f.r+=f.w*dt;o.dirty=1}
      if(o.v!=a||o.vel){ if(a){o.vel+=(260*(1-o.v)-17*o.vel)*dt;o.v+=o.vel*dt;if(abs(1-o.v)<.004&&abs(o.vel)<.05){o.v=1;o.vel=0}}else{o.v=max(0,o.v-dt*7);o.vel=0} o.dirty=1}
      if(o.fx&&o.y+o.fx.y<-1.5)o.v=0;if(o.dirty){o.dirty=0;const f=o.fx,v=max(.0001,o.v);O.position.set(o.x+(f?.x||0),o.y+(f?.y||0),o.z+(f?.z||0));O.rotation.set(f?f.r*.7:0,o.r,f?f.r:0);const xz=o.s*mix(min(1,v),1+(1-v)*.5,v>.5?.6:0);O.scale.set(xz*min(1,v*1.6),o.s*v,xz*min(1,v*1.6));O.updateMatrix();inst[o.k].setMatrixAt(o.i,O.matrix);touched.add(o.k)}}
    touched.forEach(q=>{inst[q].instanceMatrix.needsUpdate=true}); lp.forEach((o,i)=>{const v=o.fx?0:cl(o.v)*(o.k=='fire'?1.6:.62);lc[i*3]=lc[i*3+1]=lc[i*3+2]=v}); lg.attributes.color.needsUpdate=true;
    const dead=!!(st.poke&&st.poke.hit), PK=st.poke, gone=(x,z,id)=>{if(!dead)return false;if(PK.reset)return true;if(PK.kind=='wave')return hypot(x,z)>PK.R;if(hypot(x-HT.x,z-HT.z)>=PK.w)return false;if(id&&!PK['g'+id]){PK['g'+id]=1;blast(x,z,.85)}return true}; sails.visible=!!ML&&h>=6&&!gone(...ML); sails.rotation.z=t*.7; wa.visible=!!WH&&h>=52&&!gone(...WH,'w'); wheel.rotation.z=t*.22;
    train.forEach((m,i)=>{m.visible=h>=30.5&&!gone(m.position.x,m.position.z,i?0:'t');const a=t*.13-i*.082,p=RAIL(a),q=RAIL(a+.02);m.position.set(p[0],height(p[0],p[1])+.02,p[1]);m.rotation.y=-atan2(q[1]-p[1],q[0]-p[0])+(i?0:PI);m.scale.setScalar(1.22)});
    [...boats,...ships].forEach((m,i)=>{const d=m.userData;d.a+=d.w*dt*(1+st.shake);m.visible=h>=d.h||m.scale.x>.05;const s=(i<5?1.25:1.3)*(h>=d.h&&!gone(m.position.x,m.position.z)?1:0);m.scale.setScalar(m.scale.x+(s-m.scale.x)*min(1,dt*5));m.position.set(cos(d.a)*d.r,.02+.05*sin(t*1.3+i),sin(d.a)*d.r);m.rotation.set(.05*sin(t+i*2),-d.a+(d.w>0?-PI/2:PI/2),.04*sin(t*1.2+i))});
    extra.forEach(m=>{const d=m.userData;m.position.y=d.y+(d.y?.6:.05)*sin(t*.6+d.i*2);m.visible=h>=d.h&&!(dead&&d.y)});
    for(const k in decos){const m=decos[k],d=m.userData;m.position.y=d.y+d.b*sin(t*1.1+d.r*9)+(d.land?isle.position.y:0);if(k=='ufo')m.rotation.y=t*.6;else if(d.b)m.rotation.z=.05*sin(t*.9+d.r)}
    clouds.forEach((m,i)=>{m.position.x=m.userData.x+sin(t*.03+i)*4});
    ships0.forEach(m=>{const d=m.userData,a=t*d.w+d.i*2.2,on=h>=90+d.i*2&&!dead;m.visible=on;m.position.set(cos(a)*d.r,d.y+.3*sin(t*.7+d.i),sin(a)*d.r*.8);m.rotation.y=-a-PI/2});
    // ロケット
    rocket.visible=RK&&(h>=92&&!gone(6.7,1.7,'r')||launch>=0&&!dead); if(RK&&h>=92&&!dead&&launch<0){nextLaunch-=dt;if(nextLaunch<0)launch=0} let ry=0; if(launch>=0){launch+=dt;ry=launch<1.1?0:3.2*pow(launch-1.1,2.3);const L=launch<1.1?launch/1.1:1;for(let i=0;i<(launch<2.6?4:2);i++)puff(6.7+(random()-.5)*.6,isle.position.y+pady+ry-.2,1.7+(random()-.5)*.6,(random()-.5)*4*L,-1-random()*2,(random()-.5)*4*L,.24+random()*.25,1.4+random(),random()<.3?'#ffd08a':'#ffffff',0,.5);if(ry>70){launch=-1;nextLaunch=9}} rocket.position.set(6.7,pady+ry,1.7);rocket.scale.setScalar(1.12);
    if(LV[4]=='lava'&&!dead){const cy=isle.position.y+CRY;if(random()<dt*14)spark(LV[0]+(random()-.5)*.7,cy,LV[1]+(random()-.5)*.7,(random()-.5)*1.6,3+random()*3.5,(random()-.5)*1.6,.1+random()*.09,1.1+random(),{g:5,c:new T.Color(5,1.5,.25)});if(random()<dt*4)puff(LV[0],cy+.3,LV[1],.3,1.2,-.1,.5,3.4,'#6a5e60',-.1,.3)}
    if(TH.smoke.length&&h>=30&&!dead&&random()<dt*7){const s=TH.smoke[floor(random()*TH.smoke.length)];puff(s[0]+random()*.2,s[1],s[2],.35,.75,-.15,.16,3.4,'#f1efe9',-.1,.13)}
    if(TH.rail&&h>=30.5&&!dead&&random()<dt*5){const p=train[0].position;puff(p.x,p.y+.6,p.z,0,.7,0,.09,1.3,'#ffffff',0,.16)}
    if(h>=1/6&&h<1.6&&!dead&&random()<dt*5)puff(FR[0],1.5,FR[1],.1,.9,0,.09,2,'#dcd8d0',0,.12);
    ps.forEach((p,i)=>{if(p.l<=-1)return;if(p.l>0){p.l-=dt;p.vy-=p.g*dt;p.x+=p.vx*dt;p.y+=p.vy*dt;p.z+=p.vz*dt;p.s+=p.gr*dt;if(p.g>5&&p.y<-.2)p.l=0;const f=p.l>0?min(1,p.l/p.L*2.4)*min(1,(p.L-p.l)*9+.1):0;O.position.set(p.x,p.y,p.z);O.rotation.set(0,0,0);O.scale.setScalar(max(.0001,p.s*f))}else{p.l=-1;O.scale.setScalar(.0001)}O.updateMatrix();pm.setMatrixAt(i,O.matrix);pm.instanceMatrix.needsUpdate=true});
    fs.forEach((p,i)=>{if(p.l<=-1)return;if(p.l>0){p.l-=dt;const q=1-p.l/p.L,dr=Math.exp(-p.dr*dt);p.vx*=dr;p.vz*=dr;p.vy=p.vy*dr-p.g*dt;if(p.c=='fire')p.vy+=2.2*dt;p.x+=p.vx*dt;p.y+=p.vy*dt;p.z+=p.vz*dt;p.s+=p.gr*dt;const f=p.l>0?min(1,q*14+.2)*min(1,(1-q)*(p.c=='fire'?3.2:2)):0;O.position.set(p.x,p.y,p.z);O.rotation.set(0,0,0);O.scale.setScalar(max(.0001,p.s*f));if(p.c=='fire'){let k=0;while(k<3&&FIRE[k+1][0]<q)k++;tc.copy(FIRE[k][1]).lerp(FIRE[k+1][1],cl((q-FIRE[k][0])/(FIRE[k+1][0]-FIRE[k][0])))}else tc.copy(p.c);fm.setColorAt(i,tc)}else{p.l=-1;O.scale.setScalar(.0001)}O.updateMatrix();fm.setMatrixAt(i,O.matrix);fm.instanceMatrix.needsUpdate=fm.instanceColor.needsUpdate=true});
    ds.forEach((p,i)=>{if(p.l<=-1)return;p.l-=dt;p.vy-=24*dt;p.x+=p.vx*dt;p.y+=p.vy*dt;p.z+=p.vz*dt;p.r+=p.w*dt;if(p.y<-.4||p.l<=0){if(p.y<-.4&&random()<.5)puff(p.x,.1,p.z,0,3,0,.16,.5,'#ffffff',10);p.l=-1}O.position.set(p.x,p.y,p.z);O.rotation.set(p.r,p.r*.7,0);O.scale.setScalar(p.l>0?p.s:.0001);O.updateMatrix();dm.setMatrixAt(i,O.matrix);dm.instanceMatrix.needsUpdate=true});
    U.flash.value=max(0,U.flash.value-dt*1.5);lit.intensity=U.flash.value*330; if(st.fest>0){st.fest-=dt;st.fn=(st.fn||0)-dt;if(st.fn<0){firework();st.fn=.28+random()*.4}}
    // 指
    const P=st.poke; if(P){P.t+=dt;const a=P.t; if(a<P.in){const q=a/P.in,mx=HT.x+13*(1-q),my=isle.position.y+1+32*(1-q),mz=HT.z-9*(1-q);for(let i=0;i<3;i++)spark(mx,my,mz,(random()-.5)*2,(random()-.5)*2,(random()-.5)*2,.5+random()*.4,.55,{gr:.6,dr:1,c:'fire'});spark(mx,my,mz,0,0,0,.5,.1,{c:new T.Color(8,5,2)})}else{ const b=a-P.in; if(!P.tap){P.tap=1;st.shake=.3;P.cb?.('tap')}
        let k=b<.5?-.55*sin(b*13)*Math.exp(-b*8):0;
        if(b>=0){ if(!P.hit){P.hit=1;P.w=0;P.n=0;P.cb?.('hit');if(P.kind!='wave'){blast(HT.x,HT.z,P.kind=='meteor'?2.4:1.55);U.ring.value.set(HT.x,HT.z,6,.9)}else st.shake=.55}
          const e=b, WV=P.kind=='wave'; P.w=WV?0:e*13; P.R=24-e*15; if(WV&&e<1.7){U.ring.value.set(0,0,max(0,P.R),2.6);for(let i=0;i<4;i++){const w=random()*TAU;puff(cos(w)*P.R,1.6,sin(w)*P.R,-cos(w)*4,4+random()*4,-sin(w)*4,.2+random()*.3,.8,'#ffffff',12)}for(const o of items){if(o.fx||o.v<.3)continue;const d=hypot(o.x,o.z)+.01;if(d>P.R)o.fx={x:0,y:0,z:0,r:0,vx:-o.x/d*6,vz:-o.z/d*6,vy:5+random()*6,w:(random()-.5)*10}}} while(P.n<P.pts.length&&P.pts[P.n][2]<P.w){const q=P.pts[P.n++];blast(q[0],q[1],q[3]);if(P.n%3==0)P.cb?.('boom')}
          for(const o of items){if(o.fx||o.v<.3)continue;const dx=o.x-HT.x,dz=o.z-HT.z,d=hypot(dx,dz)+.3;if(d<P.w){const f=(.55+random()*.6)*(o.k==TH.crown||o.k=='pad'?.55:1);o.fx={x:0,y:0,z:0,r:0,vx:dx/d*10*f,vz:dz/d*10*f,vy:(9+random()*11)*f,w:(random()-.5)*15}}}
          U.burn.value=WV?0:min(1,e*2.2); if(!WV&&e<1.6&&random()<.7)spark((random()-.5)*7,1.4+isle.position.y,(random()-.5)*7,(random()-.5)*2,3+random()*4,(random()-.5)*2,.7+random()*.8,1.7,{gr:.8,dr:.6,c:'fire'});
          const s=ss(1.75,3.3,e);k+=-6.6*s; if(s>0&&s<1){U.ring.value.w=max(U.ring.value.w,0);for(let i=0;i<3;i++){const w=random()*TAU,g=edge(w)*(1-.5*s);puff(cos(w)*g,.1,sin(w)*g,0,2+random()*3,0,.12+random()*.25,.7,'#ffffff',9,.2)}}
          if(e>3.5&&!P.reset){P.reset=1;U.burn.value=0;st.h=st.to=0;st.dur=0;items.forEach(o=>{o.fx=null;o.v=o.b<=0&&o.d>0?1:0;o.vel=0;o.dirty=1});P.cb?.('sunk')}
          if(P.reset)U.burn.value=0;
          if(e>3.7){const q=cl((e-3.7)/1.7);k=-6.6*(1-ss(0,1,q))+sin(q*PI*2)*.25*(1-q);if(q<.7&&random()<.6){const w=random()*TAU,g=edge(w)*random();puff(cos(w)*g,.2,sin(w)*g,0,1.5,0,.16,.7,'#ffffff',8)}if(q>=1){k=0;st.poke=null;P.cb?.('risen')}} }
        st.sinkT=k;}
    }
    isle.position.y+=((st.sinkT??0)-isle.position.y)*min(1,dt*30); isle.rotation.z=dead&&isle.position.y<-1?-.06*cl(-isle.position.y/3)*cl((isle.position.y+7)/3):0; U.sink.value=isle.position.y;
    const rg=U.ring.value; if(rg.w>0){rg.z+=dt*17;rg.w=max(0,rg.w-dt*.62)}
    // カメラ
    if(!drag)vt.az+=spin*dt; const vk=1-Math.exp(-dt*3.2); for(const q in view)view[q]+=(vt[q]-view[q])*vk; st.shake=max(0,st.shake-dt*1.7); const D=view.dist*max(1,.52/cam.aspect*.93), s=st.shake*st.shake*1.1;
    cam.position.set(sin(view.az)*cos(view.el)*D+s*sin(t*61),sin(view.el)*D+s*sin(t*53),cos(view.az)*cos(view.el)*D); cam.lookAt(0,view.ty,0); cam.setViewOffset(W,HH,0,-view.off*HH,W,HH);
    sky.position.copy(cam.position); bloom.strength=.12+.38*cur.night+.16*min(1,U.flash.value)+(st.fest>0?.3:0); useB?comp.render():ren.render(scene,cam);
  }
  let last=performance.now(),run=true,gone=false,sc=0,gap=0; const loop=n=>{if(gone)return;if(run&&gap&&n-last<gap){requestAnimationFrame(loop);return}if(run){const raw=(n-last)/1000;frame(min(.05,raw)*st.speed);if(raw<.3&&!gap){slow=slow*.97+raw*.03;if(slow>.03&&useB&&++sc>90){sc=0;slow=0;if(PR>1.4){PR=1.4;resize()}else useB=false}}}last=n;requestAnimationFrame(loop)}; requestAnimationFrame(loop); const vis=()=>{run=!document.hidden;last=performance.now()};document.addEventListener('visibilitychange',vis);
  return{ ren,destroy(){gone=true;document.removeEventListener('visibilitychange',vis);ro.disconnect();scene.traverse(o=>{if(o.isInstancedMesh)o.dispose();o.material?.map?.dispose?.();o.material?.dispose?.()});Object.values(GEOS).forEach(g=>g.dispose());comp.dispose();bloom.dispose();rt.dispose();U.hmap.value.dispose();sun.shadow.map?.dispose()},fest(s){st.fest=s}, deco:setDeco, jolt(){st.shake=.8;U.flash.value=.5}, st,frame,stop(){run=false},run(){if(!run){run=true;last=performance.now()}},go(){run=true;last=performance.now()},fps(n){gap=n?1000/n-4:0},
    pick(cx,cy){const r=canvas.getBoundingClientRect(),rc=new T.Raycaster(),v=new T.Vector3();rc.setFromCamera(new T.Vector2((cx-r.left)/r.width*2-1,1-(cy-r.top)/r.height*2),cam);if(!rc.ray.intersectPlane(new T.Plane(new T.Vector3(0,1,0),-.8),v))return null;const q=rad(v.x,v.z);if(q>.8)v.multiplyScalar(.8/q);return[v.x,v.z]}, hours:()=>st.h, freeze(){st.from=st.to=st.h;st.dur=0;st.t=0}, grow(to,dur=2,ease){st.from=st.h;st.to=to;st.dur=max(.001,dur);st.t=0;st.ease=ease;if(ease=='log')st.from=0},
    jump(h){st.h=st.to=h;st.dur=0;items.forEach(o=>{o.v=o.b<=h&&h<o.d?1:0;o.vel=0;o.fx=null;o.dirty=1})},
    mood(m,now){load(target,mood(m));if(now)load(cur,mood(m))}, view(n,now){Object.assign(vt,VIEWS[n]);if(now)Object.assign(view,vt)}, spin(v){spin=v}, turn(d){vt.az-=d}, setDrag(v){drag=v}, az(v){vt.az=view.az=v},
    poke(cb,pt,kind){if(st.poke)return false;st.tease=0;const sec=kind=='meteor'?.75:0;HT.x=pt?pt[0]:.4;HT.z=pt?pt[1]:1.2;const pts=[];for(let i=0;i<60&&pts.length<15;i++){const a=random()*TAU,q=2+random()*12,x=HT.x+cos(a)*q,z=HT.z+sin(a)*q;if(rad(x,z)<.86)pts.push([x,z,q,.6+random()*.55])}pts.sort((a,b)=>a[2]-b[2]);st.poke={t:0,in:sec,cb,pts,n:0,kind};return true}, busy:()=>!!st.poke, launch(){nextLaunch=0}, NP, count:()=>items.filter(o=>!o.tr&&o.b<=st.h&&st.h<o.d).length,
    photo(w=720,hh=720){frame(0);const c=document.createElement('canvas');c.width=w;c.height=hh;const s=min(canvas.width,canvas.height)*.98,cy=canvas.height*(.5+view.off);c.getContext('2d').drawImage(canvas,(canvas.width-s)/2,cl(cy-s*.55,0,canvas.height-s),s,s,0,0,w,hh);return c.toDataURL('image/jpeg',.86)}
  };
}
