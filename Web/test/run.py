"""画面の通しテスト。Swiftの代わりに mock.js が答える。使い方: python3 -m http.server 8124 を Web で立ててから python3 test/run.py"""
import asyncio, sys, os
from playwright.async_api import async_playwright as P
OUT = os.environ.get('OUT', '/tmp/shots'); os.makedirs(OUT, exist_ok=True)
bad = 0
def ok(n, c):
    global bad
    print('OK ' if c else 'NG ', n); bad += not c
async def main():
  async with P() as p:
    b = await p.chromium.launch(args=['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
    g = await b.new_page(viewport={'width':390,'height':760})
    errs = []
    g.on('pageerror', lambda e: (errs.append(str(e)), print('ERR', e)))
    g.on('requestfailed', lambda r: print('FAIL', r.url)); g.on('response', lambda r: r.status >= 400 and print(r.status, r.url))
    await g.goto('http://127.0.0.1:8124/test/index.html'); await g.wait_for_function("window.G&&G.S&&document.querySelector('.scr.on')", timeout=120000)
    await g.add_style_tag(content='.scr,.sheet,#load{transition:none!important}')
    J = g.evaluate
    async def C(q): await J("q=>{const e=document.querySelector(q);if(!e)throw Error('no '+q);e.click()}", q); await g.wait_for_timeout(120)
    async def adv(k=8): await J(f"W.stop();for(let i=0;i<{k};i++)W.frame(.04)")
    async def shot(n, k=8): await adv(k); await g.screenshot(path=f'{OUT}/{n}.png', timeout=120000)
    scr = lambda: J("G.U.scr"); vis = lambda q: g.is_visible(q); T = lambda q: J("q=>document.querySelector(q).textContent", q)
    async def buyrow(name): await J("n=>{const r=[...document.querySelectorAll('#shopl .set>div')].find(r=>r.querySelector('dt').firstChild.textContent==n);r.querySelector('button').click()}", name); await g.wait_for_timeout(150)
    async def row(name): return await J("n=>[...document.querySelectorAll('#shopl .set>div')].find(r=>r.querySelector('dt').firstChild.textContent==n)?.querySelector('button').textContent", name)
    async def skip(): await J("MS.session.t0-=10500;mockEvent({type:'session',...MS.sess()})"); await g.wait_for_function("G.U.scr=='timer'", timeout=20000)
    async def settle():
        for _ in range(80):
            if not await J("W.busy()"): return
            await adv(20)
    async def complete(m=25):
        await J(f"G.home();G.setMin({m},false)"); await g.wait_for_timeout(80); await C('#go'); await g.wait_for_timeout(100)
        await J("MS.session.t0-=1e6;MS.end('completed')"); await g.wait_for_timeout(200)

    ok('初回はタイトル', await scr() == 'title'); await shot('01title', 60)
    await C('#start'); ok('ホームへ', await scr() == 'home'); await shot('02home')
    await J("G.setMin(1,false)"); ok('1分を選べる', '1分' == await T('#mb'))
    await C('#mb'); await J("mi.value=2000;mi.blur()"); ok('2000分も選べる', await T('#mb') == '33時間20分')
    await J("G.setMin(25,false)")
    await C('#go'); ok('初回だけルール', await scr() == 'rules'); await shot('03rules')
    await C('#rok'); await g.wait_for_timeout(100); ok('カウントダウン', await scr() == 'place'); await shot('04place')
    await C('#cancel'); ok('やめても罰なし', await scr() == 'home' and await J("G.S.deaths") == 0)
    await J("MS.speed=1"); await C('#go'); await skip(); await shot('05timer')
    await J("MS.end('completed')"); await g.wait_for_timeout(300); ok('完走', await scr() == 'done'); await shot('06done', 90)
    ok('育った', await J("G.S.worlds.south.minutes") == 25 and await J("G.S.total") == 25)
    await C('#gift'); ok('動画で飾り', '大きなアヒル' in await T('#gift'))
    await C('#rest'); await g.wait_for_timeout(200); ok('休憩が出る', await vis('#brk')); await C('#ib'); await C('#stage .x')
    # 評価のお願いと広告の回数
    for i in range(2, 9):
        await complete(); n = await J("MS.log.filter(x=>x=='interstitial').length"); await C('#again'); await g.wait_for_timeout(150)
        d = await J("MS.log.filter(x=>x=='interstitial').length") - n; ok(f'{i}回目の全画面広告={d}', d == (1 if i in (3, 4, 5, 6) else 0))
    await J("MS.breakUntil=Date.now()+3e5;mockEvent({})"); await g.wait_for_timeout(600); ok('休憩中のホームにバナー', await J("MS.banner&&document.querySelector('#home').classList.contains('ads')")); await shot('10brk'); await J("MS.breakUntil=0;mockEvent({})"); await g.wait_for_timeout(600); ok('休憩が終わると消える', not await J('MS.banner'))
    for q, n in (('#kb','rec'),('#rb','rank'),('#ib','stage'),('#sb','sett')): await C(q); ok(f'{n}にバナー', await J(f"document.getElementById('{n}').classList.contains('ads')&&MS.banner")); await shot('10'+n); await C(f'#{n} .x'); ok('閉じたらバナーも消える', not await J("MS.banner"))
    # 滅亡
    await J("MS.p.south=300;MS.alive=300;mockEvent({})"); await complete(1); await J("G.home()"); await J("MS.speed=1"); await C('#go'); await skip()
    await J("document.getElementById('c').dispatchEvent(new PointerEvent('pointerdown',{clientX:200,clientY:400,bubbles:true}))"); await g.wait_for_timeout(100); await shot('07boom', 14); await settle(); await g.wait_for_timeout(1500)
    ok('滅亡届', await scr() == 'doom' and '画面に触ったため' == await T('#x5')); ok('進み具合が0', await J("G.S.worlds.south.minutes") == 0 and await J("G.S.alive") == 0); ok('記録は残る', await J("G.S.total") > 0); print('   ', await T('#x2'), await T('#x3'), await T('#x4')); await shot('08doom')
    await C('#share'); await g.wait_for_function("MS.shared_image", timeout=20000); await J("fetch(MS.shared_image).then(r=>r.blob())")
    async def save(n):
        import base64
        open(f'{OUT}/{n}.jpg','wb').write(base64.b64decode((await J("MS.shared_image")).split(',')[1])); await J("MS.shared_image=null")
    await save('20share_doom'); print('   ', await J("MS.share_text"))
    # 裏から戻って滅亡・開き直し
    for cause, txt in (('leftApp','アプリから離れたため'),('unlocked','ロックを解除したため'),('relaunched','アプリを閉じたため')):
        await J("MS.p.south=200;mockEvent({});G.home()"); await C('#go'); await J("MS.session.t0-=11000"); await J(f"MS.end('doomed',{{cause:'{cause}',live:false,elapsed:5}})"); await settle(); await g.wait_for_timeout(200); ok(txt, await T('#x5') == txt and await T('#x2') == '3時間25分')
    await C('#isl'); await C('#go'); await J("MS.end('void')"); await g.wait_for_timeout(100); ok('再起動は無効', await scr() == 'home' and await vis('#toast')); await shot('09void')
    # 電話と、始める前に離れたとき、伏せたとき
    await C('#go'); await skip(); await J("mockEvent({type:'dark',on:true})"); await J("mockEvent({type:'dark',on:false})"); await J("MS.session.minutes=3;MS.end('completed',{call:true,live:false})"); await g.wait_for_timeout(200); ok('電話に出たら、そこまでの分', await vis('#dcall') and '3分' in await T('#dh')); await shot('09call'); await C('#again'); await g.wait_for_timeout(150)
    await C('#go'); await J("MS.session=null;mockEvent({type:'cancelled'})"); await g.wait_for_timeout(100); ok('数える前に離れたら取り消し', await scr() == 'home')
    # 売店の全商品
    await C('#hb'); await shot('11shop'); n = await J("document.querySelectorAll('#shopl .buy').length"); ok(f'売店 {n}行', n == 18)
    await C('#shop .x')
    await C('#ib'); await J("[...document.querySelectorAll('#sl button')][2].click()"); await g.wait_for_timeout(100); await shot('12buy'); await C('#bok'); await g.wait_for_timeout(300); ok('桜の島へ移る', await J("G.S.target") == 'sakura' and await scr() == 'home')
    await J("MS.p.sakura=900;mockEvent({});G.home()"); await shot('13sakura', 30)
    await C('#hb'); ok('損になる「島ぜんぶ」が残る条件', await row('島ぜんぶ') is not None)
    for nm in ('お菓子の島','火山の島'): await buyrow(nm)
    ok('残りが安い人に「島ぜんぶ」を出さない', await row('島ぜんぶ') is None)
    for nm, key in (('砂漠の島','island.desert'),('隕石','doom.meteor'),('大津波','doom.tsunami'),('号外の滅亡届','extra'),('黒板の画面','blackboard'),('集中の音','sounds'),('金の名前','goldname'),('飾りぜんぶ','decorations'),('くわしい記録','details'),('広告なし','noads')):
        await buyrow(nm); ok(nm+' を買った', await J(f"!!G.S.own['{key}']"))
    await buyrow('お守り'); ok('お守り', await row('お守り') == '持っている'); await buyrow('作者を応援する'); ok('応援ポイント', await J('G.S.cheer') == 1 and await J("document.querySelector('#shopl .pts').textContent") == '応援ポイント 1'); await shot('14shop2'); ok('大津波が使用中', await row('大津波') == '使用中'); await buyrow('隕石'); ok('隕石に切替', await row('隕石') == '使用中'); await C('#shop .x')
    ok('飾りが8つ', await J("G.S.decos.length") == 8); ok('黒板', await J("document.getElementById('app').classList.contains('board')")); await shot('15board')
    await C('#kb'); ok('広告なしでバナーが消える', not await J("document.getElementById('rec').classList.contains('ads')")); await shot('16rec'); await J("document.querySelector('#more .rl2').click()"); ok('書き出し', await J("MS.log.includes('csv')")); await C('#rec .x')
    await C('#sb'); await J("document.querySelectorAll('#ambd button')[1].click()"); await g.wait_for_timeout(80); ok('雨を選べる', await J("G.S.amb") == 'rain'); await C('#hap'); ok('振動を切れる', not await J("G.S.haptics")); await C('#nmb'); await g.fill('#bin','恒紳'); await C('#bok'); await g.wait_for_timeout(80); ok('漢字の名前は理由を言って断る', '漢字' in await J("document.querySelector('#ber').textContent") and not await J("document.querySelector('#buy').hidden")); await shot('17name'); await g.fill('#bin','コーシン'); await C('#bok'); await g.wait_for_timeout(120); ok('自分で決めた名前になる', await J("document.querySelector('#nm').textContent") == 'コーシン' and await J("document.querySelector('#buy').hidden")); await shot('17sett'); await C('#sett .x')
    # お守り
    await J("G.home()"); await C('#go'); await J("MS.session.t0-=11000;MS.end('doomed',{cause:'unlocked',live:false,elapsed:5})"); await g.wait_for_timeout(200); ok('お守りが防ぐ', await scr() == 'guard' and await J("G.S.worlds.sakura.minutes") == 900); await shot('18guard'); await C('#gok')
    # 号外
    await C('#go'); await J("MS.session.t0-=11000;MS.end('doomed',{cause:'touched',x:190,y:380,elapsed:5})"); await shot('19meteor', 22); await settle(); await g.wait_for_timeout(1500); ok('号外', await vis('#gg')); await shot('19gogai'); await C('#share'); await g.wait_for_function("MS.shared_image", timeout=20000); await save('21share_extra'); await J("MS.off.blackboard=true;mockEvent({})")
    # 共同の島
    await J("G.home()"); await C('#ib'); await C('#mlt'); await shot('22co0'); await J("mcode.value='１２３'"); await C('#mjoin'); ok('8けた以外は弾く', 'けた' in await T('#toast')); await J("mcode.value='0000 0000'"); await C('#mjoin'); await g.wait_for_timeout(100); ok('無い合言葉', '見つかりません' in await T('#toast'))
    await J("mcode.value='4827 1936'"); await C('#mjoin'); await g.wait_for_timeout(100); ok('入れた', await vis('#mhave')); await J("toast.hidden=true;MS.shared.last={name:142,cause:'touched',minutes:545,date:'12月21日'};mockEvent({})"); await shot('23co1'); await C('#minv'); ok('招待', await J("MS.log.includes('invite:48271936')"))
    await C('#mgo'); await shot('24cohome', 20); ok('共同の島のホーム', await T('#stc') == '共同の島'); await C('#go'); await J("MS.session.t0-=1e5;MS.end('completed')"); await g.wait_for_timeout(200); ok('共同の島が育つ', await J("G.S.shared.minutes") == 520 + await J("G.S.lastMinutes")); await C("#again"); await g.wait_for_timeout(150)
    await J("MS.shared.news={name:79,cause:'leftApp',minutes:545,date:'2026年12月31日'};mockEvent({type:'foreground'})"); await g.wait_for_timeout(100); await settle(); await g.wait_for_timeout(200); ok('仲間の滅亡が届く', 'が' in await T('#x5') and await T('#x1') == '共同の島'); print('   ', await T('#x5'))
    # 完成と2周目
    await J("G.home()"); await J("MS.target='south';MS.p.south=590;mockEvent({})"); await complete(25); await g.wait_for_timeout(100); ok('完成', '完成' in await T('#dh')); await shot('25clear', 60); await C('#dshare'); await g.wait_for_function("MS.shared_image", timeout=20000); await save('26share_clear'); await C('#again'); await g.wait_for_timeout(200); ok('次の島へ', await J("G.S.target") == 'snow')
    await C('#ib'); await J("[...document.querySelectorAll('#sl button')][0].click()"); await g.wait_for_timeout(200); ok('完成した島はそのまま', await T('#rest0') == '完成済み'); await C('#go'); await C('#bok'); await g.wait_for_timeout(200); ok('2周目は無人島から', await J("G.S.worlds.south.minutes") == 0 and await T('#stn') == '無人島'); await C('#ib'); await J("document.querySelector('#cvl button').click()"); await shot('27view', 40); ok('完成した姿を見る', await scr() == 'view'); await C('#vx'); await C('#stage .x')
    # 番付の状態
    await C('#rb'); await g.wait_for_timeout(100); ok('ランキングに名前が並ぶ', await J("document.querySelectorAll('#rl li').length==9&&document.querySelector('#rl .k').textContent=='1'") and await vis('#me')); await shot('28rank'); await C('#rank .x')
    for s in ('signedOut','failed'): await J(f"MS.rank='{s}'"); await C('#rb'); await g.wait_for_timeout(100); ok('番付 '+s, await vis('#rs')); await C('#rank .x')
    await J("MS.store='failed';mockEvent({})"); await C('#hb'); ok('商品が取れないとき再読み込み', await J("G.S.store") == 'ready'); await C('#shop .x')
    # はみ出し
    for w, h in ((375, 667), (430, 932)):
        await g.set_viewport_size({'width': w, 'height': h})
        for n, q in (('home',"G.home()"),('shop',"G.shop()"),('sett',"G.settings()"),('rec',"G.rec()"),('multi',"G.multi()"),('stage',"G.stages()"),('rules',"G.shut();G.show('rules')"),('place',"G.show('place')"),('doom',"G.show('doom')"),('done',"G.show('done')")):
            await J(q); await g.wait_for_timeout(1300 if n in ('doom','done') else 120)
            o = await J("(()=>{const W=innerWidth,H=innerHeight,r=[];const root=document.querySelector('.sheet.on')||document.querySelector('.scr.on');for(const e of root.querySelectorAll('*')){if(e.closest('.dial')||e.closest('.logo'))continue;const b=e.getBoundingClientRect();if(b.width&&(b.right>W+1||b.left<-1||(root.classList.contains('scr')&&(b.bottom>H+1||b.top<-1))))r.push(e.tagName+'#'+e.id+' '+[b.left,b.top,b.right,b.bottom].map(Math.round))}return r.slice(0,4)})()")
            ok(f'{w}x{h} {n} はみ出しなし {o or ""}', not o)
    await J("G.shut();G.home()"); await C('#sb'); await C('#del'); await C('#bok'); await g.wait_for_timeout(200); ok('データを消せる', await J("G.S.total") == 0)
    ok('エラーなし', not errs); print('NG', bad); await b.close()
asyncio.run(main()); sys.exit(bool(bad))
