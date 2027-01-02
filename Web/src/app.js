import {createWorld,STAGES,eraAt,eraName} from './world.js';
import {shikona} from './names.js';
import {call,on} from './native.js';
import {shareImage} from './share.js';
const $=i=>document.getElementById(i), wait=s=>new Promise(r=>setTimeout(r,s*1000));
const el=(t,c,x)=>{const e=document.createElement(t);if(c)e.className=c;if(x!=null)e.textContent=x;return e};
const ORDER=['south','snow','sakura','candy','volcano','desert'];
const DECO={duck:'大きなアヒル',parasol:'浜辺のパラソル',snowman:'雪だるま',moai:'石の顔',balloon:'気球',whale:'くじら',ufo:'円盤',rainbow:'虹',flag:'紅白ののぼり旗'}, DK=Object.keys(DECO).filter(k=>k!='flag');
const CAUSE={touched:'画面に触ったため',leftApp:'アプリから離れたため',unlocked:'ロックを解除したため',relaunched:'アプリを閉じたため'};

// S は Swift から届く状態。ここでは書き換えない。画面だけの状態は U に置く
let S=null; const U={scr:'',min:25,viewing:'south'};
const num=n=>n.toLocaleString('ja-JP'), dur=m=>{m=Math.floor(m);return (m>=60?num(Math.floor(m/60))+'時間':'')+(m%60||m<60?m%60+'分':'')}, hm=m=>`${Math.floor(m/60)}:${String(Math.floor(m%60)).padStart(2,'0')}`;
const pop=h=>Math.floor(2*Math.pow(Math.round(h*60),1.5)+1e-9);
const goal=t=>t=='co'?S.shared?.goal??1800:S.worlds[t].goal, mins=t=>t=='co'?S.shared?.minutes??0:S.worlds[t].minutes;
const toH=(m,t)=>Math.min(100,m*100/goal(t)), has=id=>!!S.own[id], target=()=>S.target;
const today=()=>{const n=new Date();return `${n.getFullYear()}年${n.getMonth()+1}月${n.getDate()}日`};

let W=null; try{W=createWorld($('c'),'south')}catch(e){console.error(e)}
// 3Dが使えない端末でも、タイマーと記録は動かす
const NOP=new Proxy({st:{h:0}},{get:(o,k)=>k in o?o[k]:k=='hours'?()=>0:k=='photo'?()=>'south.jpg':k=='poke'?cb=>{setTimeout(()=>cb('hit'),50);setTimeout(()=>cb('sunk'),700)}:k=='pick'?()=>null:k=='busy'?()=>false:()=>{}});
const three=!!W; W??=NOP;
let cur='south';
function stage(id){if(cur==id||!three)return;W.destroy();cur=id;W=createWorld($('c'),id,W.ren);globalThis.W=W;W.mood('day',1);W.view('home',1);decoOn()}
const decoOn=()=>W.deco(S.decos.filter(d=>!S.off[d]));

let bn=false; // 休憩中のホームのバナー
const homeAd=b=>{if(b==bn)return;bn=b;$('home').classList.toggle('ads',b);call('banner',{on:b})};
const show=n=>{U.scr=n;if(n!='home')homeAd(false);document.querySelectorAll('.scr').forEach(e=>{e.classList.toggle('on',e.id==n);e.inert=e.id!=n})};
let sheet=null; const REPAINT={};
const shut=()=>{sheet=null;document.querySelectorAll('.sheet').forEach(e=>{e.classList.remove('on');e.inert=true});bn=false;$('home').classList.remove('ads');call('banner',{on:false})};
const open=(i,paint)=>{const again=sheet==i;if(!again)shut();sheet=i;REPAINT[i]=paint;$(i).classList.add('on');$(i).inert=false;if(!again){$(i).scrollTop=0;const b=S.banner&&['rank','stage','rec','multi','sett'].includes(i);$(i).classList.toggle('ads',b);if(b)call('banner',{on:true})}};
document.querySelectorAll('.x').forEach(b=>b.onclick=shut);

// ---- 状態が届いた
function sync(s){const first=!S;S=s;$('app').classList.toggle('board',has('blackboard')&&!S.off.blackboard);if(first)return;if(['home','done','title'].includes(U.scr))decoOn();if(U.scr=='home')stat();if(sheet)REPAINT[sheet]?.()}
const act=async(n,a)=>{const r=await call(n,a);if(r?.state)sync(r.state);return r??{}};
on(e=>{if(e.state)sync(e.state);
  if(e.type=='result')result(e);
  if(e.type=='session')resync(e.session??e);
  if(e.type=='dark')dark(e.on);
  if(e.type=='cancelled'){dark(false);run++;sess=null;home();toast('数える前にアプリから離れたので、始めるのをやめました。')}
  if(e.type=='foreground'&&U.scr=='home')news();
  if(e.type=='join'){if(U.scr=='home'||U.scr=='title'){if(U.scr=='title')home();joinWith(e.code)}}});

// ---- 音(合成)
let ac; const snd=f=>{if(!S?.sound)return;try{ac??=new(window.AudioContext||webkitAudioContext)();ac.resume();f(ac,ac.currentTime)}catch{}};
const tone=(a,t,f0,f1,d,v,type='sine')=>{const o=a.createOscillator(),g=a.createGain();o.type=type;o.frequency.setValueAtTime(f0,t);o.frequency.exponentialRampToValueAtTime(f1,t+d);g.gain.setValueAtTime(v,t);g.gain.exponentialRampToValueAtTime(.0008,t+d);o.connect(g).connect(a.destination);o.start(t);o.stop(t+d)};
const wash=(a,t,d,v,f0,f1)=>{const b=a.createBuffer(1,a.sampleRate*d,a.sampleRate),D=b.getChannelData(0);for(let i=0;i<D.length;i++)D[i]=Math.random()*2-1;const s=a.createBufferSource(),f=a.createBiquadFilter(),g=a.createGain();s.buffer=b;f.type='lowpass';f.frequency.setValueAtTime(f0,t);f.frequency.exponentialRampToValueAtTime(f1,t+d);g.gain.setValueAtTime(v,t);g.gain.exponentialRampToValueAtTime(.0008,t+d);s.connect(f).connect(g).connect(a.destination);s.start(t)};
const boom=()=>snd((a,t)=>{tone(a,t,130,28,.9,.7);wash(a,t,.25,.5,900,120);wash(a,t+.12,1.9,.35,3800,240)}), tick=()=>snd((a,t)=>tone(a,t,900,700,.03,.05)), plink=i=>snd((a,t)=>tone(a,t,[392,440,523,587,659,784,880][i%7],[392,440,523,587,659,784,880][i%7],.22,.11,'triangle'));
const buzz=k=>call('haptic',{kind:k});
addEventListener('pointerdown',()=>snd(()=>{}),true);

// ---- 確認の紙
function ask({title,text,ok,img,note}){$('bf').hidden=true;$('buy').classList.remove('top');return new Promise(r=>{$('bn').textContent=title;$('bd').textContent=text;$('bok').textContent=ok;$('bi').hidden=!img;if(img)$('bi').src=img;$('bnote').textContent=note||'';$('bnote').hidden=!note;$('buy').hidden=false;const end=v=>{$('buy').hidden=true;r(v)};$('bok').onclick=()=>end(true);$('bno').onclick=()=>end(false)})}
let tt=0; const toast=t=>{$('toast').textContent=t;$('toast').hidden=false;clearTimeout(tt);tt=setTimeout(()=>{$('toast').hidden=true},3600)};

// ---- タイトル(初回だけ)
const T=$('title'), SAY=['だから言ったのに。','触るから。','また触った。','わざとだよね？','島がかわいそう。']; let pk=0,said=-1;
function title(){shut();show('title');W.view('title');W.mood('morning');W.spin(.045);W.jump(0);W.grow(100,15,'log')}
function pokeTitle(pt){if(W.busy()||!three)return;const me=++pk;W.freeze();W.poke(async e=>{if(me!=pk)return;
  if(e=='boom')boom();
  if(e=='hit'){boom();buzz('doom');T.dataset.s='fall';await wait(1.1);if(me!=pk||T.dataset.s!='fall')return;$('say').textContent=SAY[said=(said+1)%SAY.length];T.classList.add('said')}
  if(e=='sunk')W.mood('morning');
  if(e=='risen'){T.classList.remove('said');T.dataset.s='back';if(U.scr=='title')W.grow(100,15,'log');setTimeout(()=>{if(me==pk&&T.dataset.s=='back')T.dataset.s=''},1300)}},pt,'boom')}
let going=false; $('start').onclick=async()=>{if(going)return;going=true;while(W.busy())await wait(.1);going=false;if(U.scr!='title')return;act('seenTitle');home()}; // 爆発の途中で押されたら、終わりしだい進む

// ---- ホーム
const resting=t=>t!='co'&&mins(t)>=goal(t);
function stat(){const t=target(),h=toH(mins(t),t),k=eraAt(h);$('stc').textContent=STAGES[t].name;$('stn').textContent=eraName(t,k);$('today').textContent=dur(S.today);$('week').textContent=dur(S.week);$('rest0').textContent=resting(t)?'完成済み':dur(goal(t)-mins(t));$('go').textContent=resting(t)?'もう一度、無人島から育てる':'スマホを置いて集中';paintBreak()}
function home(){shut();const t=target();stage(t);W.fps(0);W.fest(0);show('home');W.view('home');W.mood('day');W.spin(.03);decoOn();stat();const h=toH(mins(t),t);if(Math.abs(W.hours()-h)>.01||W.st.dur)W.jump(h);setTimeout(()=>setMin(U.min,false),30);news()}
// 共同の島で仲間が触っていたら、滅亡届を見せる
async function news(){const n=S.shared?.news;if(!n||U.scr!='home'||sheet)return;await act('sharedSeen');doom({cause:`${shikona(n.name)}が${CAUSE[n.cause]??CAUSE.touched}`,target:'co',lost:n.minutes,live:false,date:n.date})}
// 休憩
let brk=0; const paintBreak=()=>{const r=Math.ceil((S.breakUntil-Date.now())/1000);clearTimeout(brk);$('brk').hidden=!(r>0);if(U.scr=='home'&&!sheet)homeAd(!!(r>0&&S.banner));if(r>0){$('brk').textContent=`休憩中　あと${Math.floor(r/60)}:${String(r%60).padStart(2,'0')}`;brk=setTimeout(()=>U.scr=='home'&&paintBreak(),500)}};
// 1分刻み。ダイヤルは24時間まで、数字を押せば上限なしで入力できる
const D=$('dial'),MAXD=1440; {const f=document.createDocumentFragment();for(let v=1;v<=MAXD;v++){const u=document.createElement('u');if(v%10==0){u.className='m';u.dataset.v=v%60?v%60:v/60+'時間'}else if(v%5==0)u.className='h';f.append(u)}D.append(f)}
let over=0; const paintMin=()=>{$('mb').textContent=dur(U.min);D.setAttribute('aria-valuenow',U.min);D.setAttribute('aria-valuetext',dur(U.min))};
const setMin=(v,sm=true)=>{v=Math.min(100000,Math.max(1,Math.floor(+v)||1));over=v>MAXD?v:0;U.min=v;paintMin();D.scrollTo({left:(Math.min(v,MAXD)-1)*22,behavior:sm&&!over?'smooth':'instant'})};
D.addEventListener('scroll',()=>{const v=Math.min(MAXD,Math.max(1,1+Math.round(D.scrollLeft/22)));if(over){if(v>=MAXD)return;over=0}if(v!=U.min&&U.scr=='home'){U.min=v;paintMin();tick()}});
D.addEventListener('keydown',e=>{const d={ArrowRight:1,ArrowUp:1,ArrowLeft:-1,ArrowDown:-1}[e.key];if(d){e.preventDefault();setMin(U.min+d)}}); D.addEventListener('click',e=>{const u=e.target.closest('u');if(u)setMin([...D.children].indexOf(u)+1)});
$('mb').onclick=()=>{$('mw').hidden=false;const i=$('mi');i.value=U.min;i.focus();i.select()};
$('mi').onblur=()=>{if($('mw').hidden)return;const v=parseInt($('mi').value,10);$('mw').hidden=true;scrollTo(0,0);if(v>=1)setMin(v,false)}; $('mok').onclick=()=>$('mi').blur(); $('mi').onkeydown=e=>{if(e.key=='Enter')$('mi').blur()};

// ---- 置く → タイマー
let run=0, sess=null, starting=false;
$('go').onclick=async()=>{if(starting)return;const t=target();
  if(resting(t)){if(await ask({title:'もう一度育てる',text:`${STAGES[t].name}を無人島から育て直します。完成した姿は「島」でいつでも見られます。`,ok:'無人島から始める'})){await act('startOver',{world:t});home()}return}
  if(!S.seenRules){show('rules');W.mood('night');return}
  begin()};
$('rok').onclick=async()=>{await act('seenRules');begin()}; $('rno').onclick=()=>home();
async function begin(){if(starting)return;starting=true;try{const r=await act('start',{minutes:U.min});if(!r.ok){home();toast(r.error||'始められませんでした。もう一度お試しください。');return}resync(r.session)}finally{starting=false}}
function resync(s){sess={...s,at:performance.now()};const me=++run;stage(s.target);if(s.startIn>0)place(me);else timer(me)}
// 伏せて画面が消えている間は、描くのを休む
const dark=b=>b?W.stop():W.run();
const left=()=>{const e=(performance.now()-sess.at)/1000;return{startIn:sess.startIn-e,remain:Math.min(sess.minutes*60,sess.remain-e)}};
function place(me){show('place');W.mood('night');W.view('timer');W.spin(.02);let shown=-1;const f=()=>{if(run!=me)return;const n=Math.ceil(left().startIn);if(n<=0)return timer(me);if(n!=shown){shown=n;$('cd').textContent='零一二三四五六七八九十'[n]??n;tick()}setTimeout(f,80)};f()}
$('cancel').onclick=async()=>{run++;sess=null;await act('cancel');home()};
function timer(me){show('timer');W.mood('night');W.view('timer');W.spin(.02);const t=sess.target,m0=mins(t),m1=Math.min(goal(t),m0+sess.minutes),q=left();$('tinfo').textContent=`${dur(sess.minutes)}の集中。${STAGES[t].name}が育っています`;
  const done=1-q.remain/(sess.minutes*60);W.jump(toH(m0+(m1-m0)*Math.max(0,done),t));W.grow(toH(m1,t),Math.max(.1,q.remain));
  setTimeout(()=>{if(run==me)W.fps(12)},12000);
  const f=()=>{if(run!=me)return;const r=Math.max(0,Math.ceil(left().remain)),m=Math.floor(r/60);$('left').textContent=(m>=60?Math.floor(m/60)+':'+String(m%60).padStart(2,'0'):m)+':'+String(r%60).padStart(2,'0');setTimeout(f,200)};f()}

// ---- 結果
function result(e){dark(false);run++;sess=null;W.fps(0);
  if(e.kind=='void'){home();toast(e.call?'1分たつ前に電話に出たので、この回は数えません。島はそのままです。':'端末が再起動したため、この回は数えません。島はそのままです。');return}
  if(e.kind=='completed')return finish(e);
  const t=e.target,at=e.before+e.elapsed;
  if(!e.live){stage(t);W.jump(toH(at,t))}
  if(e.kind=='guarded')return guard(e);
  doom({cause:CAUSE[e.cause],target:t,lost:at,live:e.live,pt:e.live&&e.x!=null?W.pick(e.x,e.y):null})}
let fin=null;
function finish(e){const t=e.target,from=toH(e.before,t),to=toH(e.after,t);fin={...e,watched:false};stage(t);
  show('done');W.mood(e.finished?'night':'morning');W.view('done');W.spin(.06);W.jump(from);decoOn();const sm=$('sumi');sm.classList.remove('go');void sm.offsetWidth;sm.classList.add('go');sm.textContent=e.finished?'祝':'済';buzz('done');
  const nx=ORDER.find(o=>o!=t&&S.worlds[o].open&&!resting(o));
  $('dh').textContent=e.finished?`${STAGES[t].name}、完成`:`${dur(e.minutes)}、集中しました`;$('dcall').hidden=!e.call;$('dp').textContent=dur(S.today);$('dt2').textContent=e.finished?'この島は':'人口';
  gift();$('again').textContent=e.finished&&nx&&t!='co'?'次の島へ':'次の時間を決める';$('dshare').hidden=!e.finished;$('rest').hidden=!!e.finished;
  $('again').onclick=()=>leave(false,e.finished&&nx&&t!='co'?nx:null);$('rest').onclick=()=>leave(true,null);
  if(e.finished)setTimeout(()=>{if(U.scr=='done'){W.fest(14);W.launch();fin.pic=null}},2600);
  const p0=pop(from),p1=pop(to);$('dd').textContent=e.finished?'もう滅びません':num(p0)+'人';
  setTimeout(()=>{if(U.scr!='done')return;W.grow(to,2.2);for(let i=0;i<7;i++)setTimeout(()=>plink(i),i*280);const s=performance.now(),f=q=>{const z=Math.min(1,(q-s)/2200);if(!e.finished)$('dd').textContent=num(Math.round(p0+(p1-p0)*(1-(1-z)**3)))+'人';if(z<1&&U.scr=='done')requestAnimationFrame(f);else if(U.scr=='done'&&!e.finished)setTimeout(()=>U.scr=='done'&&call('review'),900)};requestAnimationFrame(f)},700)}
let leaving=false; async function leave(rest,world){if(leaving)return;leaving=true;try{await act('leaveDone',{rest,world,watched:fin.watched,finished:!!fin.finished})}finally{leaving=false}home()}
const nextDeco=()=>DK.find(d=>!S.decos.includes(d));
function gift(){const g=$('gift');g.hidden=!nextDeco()||!(has('noads')||S.rewardReady);g.disabled=false;g.textContent=has('noads')?'飾りをもらう':'動画を見て飾りをもらう'}
$('gift').onclick=async()=>{const g=$('gift');if(g.disabled)return;g.disabled=true;g.textContent='準備しています';const r=await act('gift');if(r.deco){fin.watched=true;decoOn();g.textContent=`「${DECO[r.deco]}」をもらいました`}else{gift();if(r.error)toast(r.error)}};
$('dshare').onclick=async()=>{const t=fin.target;share({kind:'clear',name:STAGES[t].name,time:dur(goal(t)),date:today(),pic:W.photo()},`${STAGES[t].name}が完成した。${dur(goal(t))}、スマホを触らなかった。`)};

// ---- 滅亡
let last=null;
function doom({cause,target:t,lost,live,pt,date}){run++;stage(t);const nm=STAGES[t].name,h=toH(lost,t);if(!live){W.jump(h);W.mood('night',1)}W.freeze();const pic=W.photo();W.view('doom');W.spin(0);show('');shut();
  const fx=has('doom.'+S.fx)?S.fx:'boom';buzz('doom');
  W.poke(e=>{if(e=='boom')boom();if(e=='hit'){fx=='tsunami'?snd((a,k)=>wash(a,k,2.8,.5,400,2600)):boom();buzz('doom')}
    if(e=='sunk'){W.mood('day');last={name:nm,time:dur(lost),era:eraName(t,eraAt(h)),pop:num(pop(h))+'人',cause,pic,date:date||today()};
      $('pic').src=$('gpic').src=pic;$('x1').textContent=nm;$('x2').textContent=last.time;$('x3').textContent=last.era;$('x4').textContent=last.pop;$('x5').textContent=cause;$('xd').textContent=$('gd').textContent=last.date;
      $('gh').textContent=`${nm}、滅亡`;last.text=`${last.time}育てた「${last.era}」が${last.date.replace(/^\d+年/,'')}、${cause}滅亡した。人口${last.pop}。`;$('gt').textContent=last.text;$('doom').classList.toggle('g2',has('extra')&&!S.off.extra);
      const m=$('metsu');m.classList.remove('go');void m.offsetWidth;m.classList.add('go');setTimeout(()=>{snd((a,k)=>{tone(a,k,150,60,.16,.5);wash(a,k,.05,.3,1800,300)});buzz('stamp')},930);show('doom')}},pt,{meteor:'meteor',tsunami:'wave'}[fx]??'boom')}
$('share').onclick=()=>{const L=last;if(L)share($('doom').classList.contains('g2')?{...L,kind:'extra'}:{...L,kind:'doom',rows:[['島名',L.name],['育てた時間',L.time],['時代',L.era],['人口',L.pop],['原因',L.cause]]},`スマホを触ったら、${L.time}育てた島が滅んだ。`)};
async function share(o,text){try{await call('share',{image:await shareImage(o),text})}catch(e){console.error(e);toast('画像を作れませんでした。')}}
$('isl').onclick=home; $('oth').onclick=()=>{home();stages()};
function guard(e){W.jolt();W.spin(.02);buzz('stamp');snd((a,t)=>{tone(a,t,1320,1310,1.4,.2);tone(a,t,1980,1970,1.1,.08)});$('ud').textContent=today();$('u1').textContent=STAGES[e.target].name;$('u2').textContent=CAUSE[e.cause];show('guard')}
$('gok').onclick=home;

// ---- 島
function stages(){$('dcn').textContent=`${S.decos.length} / ${DK.length+(S.decos.includes('flag')?1:0)} 集めた`;$('mln').textContent=S.shared?`育てた時間 ${dur(S.shared.minutes)}　${S.shared.members.length}人`:'友達と1つの島を育てる。滅亡も共同責任';
  $('sl').replaceChildren(...ORDER.map(id=>{const w=S.worlds[id],b=el('button'),s=el('span'),im=new Image(),d=el('div');im.src=id+'.jpg';im.alt='';s.append(im);d.append(el('b','m',STAGES[id].name),el('small','',resting(id)?'完成済み':w.minutes?`完成まで ${dur(goal(id)-w.minutes)}`:`${goal(id)/60}時間で完成`),el('em','',target()==id?'いま育てている島':w.open?(w.clears?`完成${w.clears}回`:''):id=='snow'?'南の島の完成で開く':price(w.product)));b.append(d,s);
    b.onclick=async()=>{if(w.open){await act('select',{target:id});home()}else if(w.product&&await ask({title:STAGES[id].name,text:PR[w.product][1],ok:`${price(w.product)}で買う`,img:id+'.jpg',note:'買い切りです。滅亡しても消えません。'})&&await buy(w.product)){await act('select',{target:id});home()}};return b}));
  const done=ORDER.filter(id=>S.worlds[id].clears);$('cv').hidden=!done.length;$('cvl').replaceChildren(...done.map(id=>{const b=el('button','lnk',`${STAGES[id].name}の完成した姿`);b.onclick=()=>viewIsland(id);return b}));
  open('stage',stages)}
$('ib').onclick=$('stb').onclick=stages;
function viewIsland(id){shut();stage(id);W.jump(100);W.view('home');W.mood('night');W.spin(.05);decoOn();W.fest(8);show('view')} $('vx').onclick=()=>{home();stages()};
$('dcb').onclick=()=>decoList();
function decoList(){$('dl').replaceChildren(...[...DK,...(S.decos.includes('flag')?['flag']:[])].map(k=>{const r=el('div'),dd=el('dd');if(S.decos.includes(k)){const b=el('button','buy',S.off[k]?'置く':'しまう');b.onclick=()=>act('toggle',{key:k});dd.append(b)}r.append(el('dt','',S.decos.includes(k)?DECO[k]:'まだ持っていない飾り'),dd);return r}));open('deco',decoList)}

// ---- 共同の島
$('mlt').onclick=()=>{multi();if(S.shared)act('sharedRefresh')};
function multi(){const c=S.shared;$('mnone').hidden=!!c;$('mhave').hidden=!c;if(c){const top=Math.max(1,...c.members.map(m=>m.minutes)),left=c.goal-c.minutes;
    $('ccode').textContent=c.code.replace(/(\d{4})(\d{4})/,'$1 $2');$('ch').textContent=dur(c.minutes);$('crest').textContent=left>0?`完成まで あと${dur(left)}`:'完成済み';$('cbar').style.width=Math.min(100,c.minutes/c.goal*100)+'%';$('cnum').textContent=`仲間 ${c.members.length}人`;
    $('mt').replaceChildren(...c.members.map(m=>{const r=el('li'),g=el('span','g'),b=el('i');b.style.width=m.minutes/top*100+'%';g.append(b);r.append(el('b','',shikona(m.name)+(m.me?'（あなた）':'')),el('span','h',dur(m.minutes)),g,el('span',m.today?'d on':'d',m.today?`今日 ${dur(m.today)}`:'今日はまだ'));return r}));
    $('cl').hidden=!c.last;if(c.last)$('cl').textContent=`前回の滅亡は${c.last.date}。${shikona(c.last.name)}が${CAUSE[c.last.cause]??CAUSE.touched}、${dur(c.last.minutes)}が消えました。`;
    $('cs').hidden=!c.note;$('cs').textContent=c.note||'';$('cinv').hidden=c.members.length>=5}
  open('multi',multi)}
const coop=async(b,n,a)=>{b.disabled=true;const r=await act(n,a);b.disabled=false;if(r.error)toast(r.error);return !r.error};
$('mnew').onclick=e=>coop(e.target,'sharedCreate');
$('mjoin').onclick=()=>joinWith($('mcode').value); $('mcode').onkeydown=e=>{if(e.key=='Enter')e.target.blur()};
async function joinWith(v){const code=(v||'').normalize('NFKC').replace(/\D/g,'');multi();if(S.shared){if(S.shared.code!=code)toast('いまの共同の島を出ると、別の島に入れます。');return}$('mcode').value=code;if(code.length!=8)return toast('合言葉は数字8けたです。');await coop($('mjoin'),'sharedJoin',{code})}
$('minv').onclick=()=>call('invite',{code:S.shared.code});
$('mgo').onclick=async()=>{await act('select',{target:'co'});home()};
$('mout').onclick=async e=>{if(await ask({title:'島を出る',text:'あなたが育てた時間は島に残ります。もう一度入るには合言葉が要ります。',ok:'島を出る'}))coop(e.target,'sharedLeave')};

// ---- 売店
const PR={all:['全部入り','広告なし、島ぜんぶ、下の買い切りぜんぶ'],islands:['島ぜんぶ','有料の4島'],noads:['広告なし','広告が消える。飾りは動画なしでもらえる'],
 'island.sakura':['桜の島','20時間で完成。最後は花の都'],'island.candy':['お菓子の島','15時間で完成。最後はお菓子の国'],'island.volcano':['火山の島','30時間で完成。最後は飛行船の都'],'island.desert':['砂漠の島','50時間で完成。最後は太陽の都'],
 'doom.meteor':['隕石','滅亡のとき、空から落ちてくる'],'doom.tsunami':['大津波','滅亡のとき、波にのまれて沈む'],extra:['号外の滅亡届','滅亡届が新聞の号外になる'],blackboard:['黒板の画面','白い紙を黒板に変える'],sounds:['集中の音','雨・波・焚き火。集中している間だけ流れる'],goldname:['金の名前','ランキングの名前が金色になる'],decorations:['飾りぜんぶ','8種類が全部そろう'],details:['くわしい記録','月と年の合計、書き出し'],
 charm:['お守り','次の滅亡を1回だけ防ぐ。ランキングの時間は0に戻る。共同の島には効かない'],tip:['作者を応援する','応援ポイントが1つもらえる']};
const price=id=>S.products[id]?.price??'';
let buying=false; async function buy(id){if(buying)return false;buying=true;if(sheet)REPAINT[sheet]?.();try{const r=await act('buy',{id});if(r.error)toast(r.error);if(r.pending)toast('承認を待っています。承認されると自動で使えます。');if(r.ok&&id=='tip')toast(`応援ありがとうございます。応援ポイントが${num(S.cheer)}になりました。`);return !!r.ok}finally{buying=false;if(sheet)REPAINT[sheet]?.()}}
function shop(){const L=$('shopl'),y0=$('shop').scrollTop;L.replaceChildren();
  if(S.store!='ready'){const p=el('p','note',S.store=='failed'?'いま商品を読み込めません。通信を確かめて、もう一度お試しください。':'商品を読み込んでいます。');L.append(p);if(S.store=='failed'){const b=el('button','lnk rl2','もう一度読み込む');b.onclick=()=>act('reloadStore');L.append(b)}}
  const G=[['まとめて',['all','islands'].filter(k=>S.products[k]?.show)],['広告',['noads']],['島',['island.sakura','island.candy','island.volcano','island.desert']],['滅亡のしかた',['boom','doom.meteor','doom.tsunami']],['見た目と音',['extra','blackboard','sounds','goldname','decorations']],['記録',['details']],['お守り',S.charmSale||S.charm?['charm']:[]],['応援',['tip']]];
  for(const [t,ids] of G){if(!ids.length)continue;const p=el('p','note'),dl=el('dl','set');p.append(el('b','',t));L.append(p,dl);
    for(const id of ids){const r=el('div'),dt=el('dt'),dd=el('dd'),b=el('button','buy'),[n,d]=PR[id]||['爆発','はじめから使える'],fx=id=='boom'?'boom':id.startsWith('doom.')?id.slice(5):null,sv=S.products[id]?.saving;dt.append(n,el('small','',d+(sv?`。ばらで買うより${sv}安い`:'')));let f=null;
      const sale=()=>{b.textContent=price(id)||'準備中';if(price(id)&&!buying)f=()=>buy(id)};
      if(id=='charm')S.charm?b.textContent='持っている':sale();
      else if(id=='tip'){sale();if(S.cheer)dt.append(el('small','pts',`応援ポイント ${num(S.cheer)}`))}
      else if(fx&&(fx=='boom'||has(id))){b.textContent=S.fx==fx?'使用中':'使う';f=()=>act('setFx',{fx})}
      else if(!has(id))sale();
      else if(id=='blackboard'||id=='extra'){b.textContent=S.off[id]?'使う':'使用中';f=()=>act('toggle',{key:id})}
      else b.textContent='購入済み';
      b.disabled=!f;b.onclick=f;dd.append(b);r.append(dt,dd);dl.append(r)}}
  open('shop',shop);$('shop').scrollTop=y0}
$('hb').onclick=()=>{shop();if(S.store=='failed')act('reloadStore')};
$('rst').onclick=async e=>{e.target.disabled=true;const r=await act('restore');e.target.disabled=false;toast(r.error||'購入を確認しました。')};

// ---- 設定
const sw=(i,v)=>$(i).setAttribute('aria-checked',!!v);
function settings(){$('tot').textContent=dur(S.total);$('best').textContent=dur(S.best);$('dc').textContent=S.deaths+'回';$('cheer').hidden=!S.cheer;$('cheern').textContent=num(S.cheer||0);sw('snd',S.sound);sw('hap',S.haptics);sw('join',S.join);sw('nst',S.notifyStreak);sw('nwk',S.notifyWeekly);$('nm').textContent=shikona(S.name);$('nm').className=has('goldname')?'gold':'';
  const p=el('div','pick');if(has('sounds')){for(const [k,t] of[['none','なし'],['rain','雨'],['sea','波'],['fire','焚き火']]){const b=el('button',S.amb==k?'on':'',t);b.setAttribute('aria-pressed',S.amb==k);b.onclick=()=>act('setAmb',{amb:k});p.append(b)}$('ambd').replaceChildren(p)}else{const b=el('button','buy',price('sounds')||'準備中');b.disabled=!price('sounds')||buying;b.onclick=()=>buy('sounds');$('ambd').replaceChildren(b)}
  open('sett',settings)}
$('sb').onclick=settings; $('nmb').onclick=$('men2').onclick=()=>naming();
// 名前を決める。使えない文字は、閉じずにその場で言う
async function naming(){const i=$('bin'),p=ask({title:'ランキングの名前',text:'ひらがな・カタカナ・英数字で8文字まで。ランキングと共同の島で、ほかの人にも見えます。本名は入れないでください。',ok:'この名前にする'});
  $('buy').classList.add('top');$('bf').hidden=false;$('ber').textContent='';i.value=S.ownName?shikona(S.name):'';i.focus();
  const close=()=>{i.blur();scrollTo(0,0);$('bno').click()},done=()=>{close();settle()},settle=()=>{if(sheet=='rank')rank(board);else if(sheet=='sett')settings()};
  $('bok').onclick=async()=>{const r=await act('rename',{text:i.value});if(r.error)$('ber').textContent=r.error;else done()};
  $('brd').onclick=async()=>{await act('rename');done()};i.onkeydown=e=>{if(e.key=='Enter'&&!e.isComposing)$('bok').click()};await p;scrollTo(0,0)}
// ランキングでほかの人の名前を押したとき
async function hideName(a){if(a.me||!await ask({title:shikona(a.name),text:'この名前を見えなくして、別の名前に置きかえますか。',ok:'この名前を隠す',note:'いやな名前は、設定の「お問い合わせ」から知らせてください。'}))return;await act('hideName',{key:a.key});rank(board)}
for(const [i,k] of[['snd','sound'],['hap','haptics'],['join','join'],['nst','notifyStreak'],['nwk','notifyWeekly']])$(i).onclick=()=>act('setting',{key:k,on:$(i).getAttribute('aria-checked')!='true'});
for(const [i,w] of[['lpr','privacy'],['lct','contact']])$(i).onclick=()=>call('open',{page:w});
$('lgs').onclick=()=>call('shareLog');
$('del').onclick=async()=>{if(await ask({title:'データを消す',text:'島、記録、飾り、共同の島の参加をすべて消します。元に戻せません。買い切りの商品は「購入を復元する」で戻ります。お守りは戻りません。',ok:'すべて消す'})){await act('erase');home();toast('データを消しました。')}};

// ---- 記録
$('kb').onclick=()=>rec();
function rec(){$('k1').textContent=dur(S.today);$('k2').textContent=dur(S.week);$('k3').textContent=dur(S.total);$('strk').textContent=S.streak?`集中した日のハンコ（${S.streak}日連続）`:'集中した日のハンコ';
  $('card').replaceChildren(...S.days.map(d=>{const li=el('li');li.append(el('span','',d.label),el('i',d.minutes?'':'no','済'),el('span','',hm(d.minutes)));return li}));more();open('rec',rec)}
function more(){const M=$('more'),p=el('p','note');M.replaceChildren();p.append(el('b','','くわしい記録'));M.append(p);
  if(!has('details')){const b=el('button','buy',price('details')||'準備中');b.style.margin='10px 16px 0';b.disabled=!price('details')||buying;b.onclick=()=>buy('details');M.append(el('p','note','月と年の合計と、記録の書き出しが使えます。'),b);return}
  const top=Math.max(1,...S.months.map(m=>m.minutes)),g=el('div','bars');for(const m of S.months){const r=el('div'),w=el('span'),i=el('i');i.style.width=m.minutes/top*100+'%';w.append(i);r.append(el('span','',m.label),w,el('span','',hm(m.minutes)));g.append(r)}
  const b=el('button','lnk rl2','記録を書き出す（CSV）');b.onclick=()=>call('exportCSV');M.append(g,...S.years.map(y=>el('p','note',`${y.year}年の合計　${dur(y.minutes)}`)),b)}

// ---- ランキング
let board=0,rk=0;
$('rb').onclick=()=>rank(0);$('t0').onclick=()=>rank(0);$('t1').onclick=()=>rank(1);
async function rank(k){board=k;const me=++rk;paintRank({status:'loading',rows:[]});const r=await call('rank',{board:k});if(me==rk&&sheet=='rank')paintRank(r)}
const RS={notYet:'最初のランキングは、1月2日（土）の0時に始まります。それまでは、だれの名前も載りません。始まったあとにアプリを開くと、続いた時間が載ります。',loading:'ランキングを読み込んでいます。',signedOut:'ランキングを見るには、iPhoneの「設定」でGame Centerにサインインしてください。タイマーはサインインなしで使えます。',failed:'いまランキングを読み込めません。通信を確かめて、もう一度開いてください。'};
function paintRank(r){$('t0').setAttribute('aria-selected',!board);$('t1').setAttribute('aria-selected',!!board);const ok=r.status=='ok',rows=ok?r.rows:[];$('rs').hidden=ok&&rows.length>0;$('rs').textContent=RS[r.status]??(board?'今週はまだ、だれも滅亡していません。':'まだだれも載っていません。1回集中すると載ります。');$('rl').hidden=!rows.length;
  $('rl').replaceChildren(...rows.map(a=>{const li=el('li',(a.me?'me':'')+(a.rank<=3?' top':''));li.append(el('span','k',num(a.rank)),el('span','n'+(a.gold?' gold':''),shikona(a.name)),el('span','t',dur(a.minutes)));li.onclick=()=>hideName(a);return li}));
  const wait=r.status=='notYet',m=ok&&r.me||((ok||wait)&&{rank:0,minutes:board?0:S.alive});$('me').hidden=!m;if(m){$('mer').textContent=m.rank?`${num(m.rank)}位`:wait?'開始前':'まだ載っていません';$('men').textContent=shikona(S.name);$('men').className=has('goldname')?'gold':'';$('met').textContent=m.minutes?dur(m.minutes):''}
  $('rn').textContent=(board?'土曜0時から数えて、1回で失った時間が長い順。':'滅亡せずに続いた時間が長い順。1週間集中しないと外れます。')+(S.join?'':'設定で「ランキングに載る」が切になっているので、あなたは載りません。');open('rank',()=>{})}

// ---- 触る
let px=null,py=0,mv=0; const C=$('c');
C.addEventListener('pointerdown',e=>{if(U.scr=='timer'){call('touch',{x:e.clientX,y:e.clientY});return}px=e.clientX;py=e.clientY;mv=0;C.setPointerCapture?.(e.pointerId)});
C.addEventListener('pointermove',e=>{if(px==null)return;const d=e.clientX-px;px=e.clientX;py=e.clientY;mv+=Math.abs(d);if(['home','done','view'].includes(U.scr)){W.setDrag(1);W.turn(d*.008)}});
C.addEventListener('pointerup',()=>{if(px==null)return;const pt=W.pick(px,py);px=null;W.setDrag(0);if(U.scr=='title'&&mv<12)pokeTitle(pt)});C.addEventListener('pointercancel',()=>{px=null;W.setDrag(0)});

// ---- 始まり
(async()=>{const r=await call('ready');globalThis.W=W;sync(r.state);U.min=S.lastMinutes||25;paintMin();W.mood('morning',1);W.view(S.seenTitle?'home':'title',1);
  if(r.session)resync(r.session);else if(r.result)result({...r.result,live:false});else if(S.seenTitle)home();else title();
  if(r.join)joinWith(r.join);
  requestAnimationFrame(()=>requestAnimationFrame(()=>$('load').classList.add('off')));call('shown')})();
globalThis.G={get S(){return S},U,has,home,stages,shop,rec,settings,rank,multi,setMin,result,doom,show,open,shut,title,begin,stage,decoList};
