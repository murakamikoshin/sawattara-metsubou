import MetsubouCore
import Observation
import StoreKit
import UIKit
import UserNotifications

/// アプリの中心。数字と規則はここと Core が持ち、画面(Web)には写しだけを渡す。
@MainActor
@Observable
final class AppModel {
    @ObservationIgnored let session = SessionController()
    @ObservationIgnored let shop = Shop()
    @ObservationIgnored let ads = Ads()
    @ObservationIgnored let ranking = Ranking()
    @ObservationIgnored let islands = SharedIslands()
    @ObservationIgnored let ambient = Ambient()
    @ObservationIgnored private var s = Saved.load()
    @ObservationIgnored private var config = RemoteConfig.saved
    @ObservationIgnored private var pendingResult: [String: Any]?
    @ObservationIgnored private var pendingJoin: String?
    @ObservationIgnored private var flushing: Task<Void, Never>?
    /// 画面(Web)へ出来事を送る口
    @ObservationIgnored var emit: (([String: Any]) -> Void)?

    /// 画面が準備できたか。できていないときは、タイマーだけネイティブで出す
    var webReady = false
    var bannerOn = false
    private(set) var adsStarted = false

    init() {
        s.game.charm = CharmBox.charm.count
        session.onResult = { [weak self] in self?.finished($0) }
        session.onResume = { [weak self] in self?.tellSession() }
        session.onLeft = { [weak self] f in
            self?.ambient.stop()
            var t = "育てていた島", solo = true
            if case .shared = f.target { t = "共同の島"; solo = false }
            Notices.now("doomed", title: f.charmed && solo ? "お守りが身代わりになりました" : "\(t)が滅亡しました", body: "集中の途中で、アプリから離れたためです。")
        }
        session.onCancelled = { [weak self] in self?.ambient.stop(); self?.emit?(["type": "cancelled"]) }
        session.onDark = { [weak self] in self?.emit?(["type": "dark", "on": $0]) }
        UNUserNotificationCenter.current().delegate = NoticeSound.shared
        shop.onChange = { [weak self] in self?.push() }
        shop.onCharm = { [weak self] in self?.addCharm() }
        // 1回の応援で1ポイント。集めた数が見えるだけで、何かと交換はできない
        shop.onCheer = { CharmBox.cheer.set(CharmBox.cheer.count + 1) }
        ads.onChange = { [weak self] in self?.adsStarted = self?.ads.started ?? false; self?.push() }
        ranking.onSignIn = { [weak self] in self?.renewRank() }
        // アプリが終わっている間に決まった結果は、session の初期化で出ている
        if let r = session.result { finished(r) }
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.foreground() }
        }
    }

    func start() {
        shop.start()
        ranking.start()
        if Ads.asked, !owns(.noAds) { Task { await ads.start() } }
        Task { if let c = await RemoteConfig.fetch() { config = c; push() } }
        if session.session != nil { playAmbient() }
    }

    private func foreground() {
        planNotices()
        renewRank()
        Task {
            await flush()
            if s.shared != nil, session.session == nil { await refreshShared() }
            emit?(["type": "foreground", "state": snapshot()])
        }
        if Ads.asked, !owns(.noAds) { Task { await ads.preload() } }
    }

    func open(_ url: URL) {
        guard let c = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "c" })?.value, SharedIsland.isCode(c) else { return }
        if webReady, session.session == nil { emit?(["type": "join", "code": c]) } else { pendingJoin = c }
    }

    // MARK: 1回の結果

    private func finished(_ r: SessionController.Result) {
        ambient.stop()
        let f = r.session, day = Day(date: Date())
        var target = "south", o: Outcome?
        if case .solo(let w) = f.target { target = w.rawValue } else { target = "co" }
        var cause: DoomCause?
        switch r.verdict {
        case .running: return
        case .completed: o = s.game.complete(id: f.id, minutes: f.minutes, target: f.target, on: day)
        case .doomed(let c): cause = c; o = s.game.doom(id: f.id, minutes: f.minutes, target: f.target, charmed: f.charmed)
        case .void: o = Outcome(kind: .void, minutes: f.minutes, before: 0, after: 0)
        }
        session.dismissResult()
        guard var o else { return }
        CharmBox.charm.set(s.game.charm)
        if case .shared(let code) = f.target, o.kind != .void {
            let before = s.shared?.minutes ?? 0
            o.before = before
            if o.kind == .completed {
                if let i = s.shared, let me = islands.uid { s.shared = i.adding(f.minutes, by: me, name: s.name, on: day) }
                o.after = s.shared?.minutes ?? min(SharedIsland.goal, before + f.minutes)
                o.finishedIsland = before < SharedIsland.goal && o.after >= SharedIsland.goal
            } else {
                o.after = 0
                if var i = s.shared {
                    i.last = .init(uid: islands.uid ?? "", name: s.name, cause: cause?.rawValue ?? "touched", minutes: i.minutes, at: Date())
                    i.minutes = 0
                    i.epoch += 1
                    s.shared = i
                    s.seenEpoch = i.epoch
                }
            }
            s.outbox.append(.init(code: code, minutes: f.minutes, day: day.value, cause: o.kind == .completed ? nil : cause?.rawValue))
            Task { await flush(); push() }
        }
        save()
        sendRank(o)
        planNotices()

        var e: [String: Any] = ["type": "result", "kind": o.kind.rawValue, "target": target, "minutes": f.minutes, "elapsed": r.elapsed / 60,
                                "before": o.before, "after": o.after, "finished": o.finishedIsland, "live": r.live]
        if f.cutByCall == true { e["call"] = true }
        if let cause { e["cause"] = cause.rawValue }
        if let p = r.point { e["x"] = p.x; e["y"] = p.y }
        if webReady, let emit { e["state"] = snapshot(); emit(e) } else { pendingResult = e }
    }

    private func tellSession() { if let j = sessionJSON() { emit?(["type": "session", "session": j]) } }

    private func sessionJSON() -> [String: Any]? {
        guard let f = session.session else { return nil }
        let e = f.elapsed(at: DeviceClock.mono)
        var t = "co"
        if case .solo(let w) = f.target { t = w.rawValue }
        return ["minutes": f.minutes, "target": t, "startIn": -e, "remain": min(f.duration, max(0, f.duration - e))]
    }

    // MARK: 番付

    private func sendRank(_ o: Outcome) {
        guard s.join else { return }
        let c = Shikona.context(name: s.name, gold: owns(.goldName))
        Task {
            if let l = o.rankLost { await ranking.submit(l, to: .lost, context: c) }
            if let a = o.rankAlive { await ranking.submit(a, to: .alive, context: c) }
        }
    }

    /// 週が変わって最初に開いたとき、生存中の分数を送り直す
    private func renewRank() {
        let w = Day(date: Date()).boardWeek
        guard s.join, s.rankWeek != w.value, s.game.alive > 0, s.game.studied(last: 7, endingAt: Day(date: Date())) > 0 else { return }
        s.rankWeek = w.value
        save()
        let m = s.game.alive, c = Shikona.context(name: s.name, gold: owns(.goldName))
        Task { await ranking.submit(m, to: .alive, context: c) }
    }

    private func resendRank() {
        guard s.join, s.game.alive > 0 else { return }
        let m = s.game.alive, c = Shikona.context(name: s.name, gold: owns(.goldName))
        Task { await ranking.submit(m, to: .alive, context: c) }
    }

    // MARK: 共同の島

    private func take(_ i: SharedIsland) {
        let firstTime = s.shared?.code != i.code
        s.shared = i
        if firstTime { s.seenEpoch = i.epoch }
        s.sharedNote = i.isAsleep(now: Date()) ? "14日間だれも集中していないので、島は眠っています。だれかが集中すると目を覚まします。" : nil
        if i.members.count >= 2 { s.flag = true }
        save()
    }

    func refreshShared() async {
        guard let code = s.shared?.code, s.outbox.isEmpty else { return }
        do {
            let i = try await islands.fetch(code)
            guard s.shared?.code == code else { return }
            guard let me = islands.uid, i.members[me] != nil else { dropShared(); return }
            take(i)
        } catch SharedIslands.Failure.notFound { dropShared() } catch let f as SharedIslands.Failure { s.sharedNote = f.message } catch {}
        push()
    }

    private func dropShared() {
        s.shared = nil
        s.onShared = false
        s.outbox = []
        s.sharedNote = nil
        save()
        push()
    }

    /// ためてある結果を順に送る。つながらなければ、次に開いたときにまた試す
    private func flush() async {
        if let flushing { return await flushing.value }
        let t = Task { @MainActor in
            while let o = s.outbox.first {
                do {
                    let island: SharedIsland
                    if let c = o.cause {
                        island = try await islands.doom(o.code, cause: c, name: s.name)
                    } else {
                        island = try await islands.finish(o.code, minutes: o.minutes, name: s.name, day: Day(o.day))
                    }
                    if !s.outbox.isEmpty { s.outbox.removeFirst() }
                    if o.cause != nil { s.seenEpoch = island.epoch }
                    if s.shared?.code == o.code { take(island) }
                } catch SharedIslands.Failure.offline {
                    s.sharedNote = "まだ島に届いていません。あなたの分は端末に残っていて、つながったときに足されます。"
                    break
                } catch SharedIslands.Failure.crowded {
                    s.sharedNote = "共同の島が混み合っています。あなたの分は端末に残っていて、あとで足されます。"
                    break
                } catch {
                    if !s.outbox.isEmpty { s.outbox.removeFirst() } // 島から抜けたなど、もう反映できない分
                }
                save()
            }
            save()
        }
        flushing = t
        await t.value
        flushing = nil
    }

    /// 裏での更新。仲間が滅亡させていたら知らせる
    func backgroundCheck() async {
        guard s.shared != nil, session.session == nil else { return }
        let before = s.shared?.epoch ?? 0
        await flush()
        await refreshShared()
        if let i = s.shared, i.epoch > before, let l = i.last, l.uid != islands.uid {
            Notices.now("shared", title: "共同の島が滅亡しました", body: "\(shown(l.name))がスマホを使ったためです。")
        }
    }
    var wantsBackgroundCheck: Bool { s.shared != nil }

    // MARK: 画面からの頼みごと

    func handle(_ name: String, _ a: [String: Any]) async -> [String: Any] {
        var r: [String: Any] = [:]
        switch name {
        case "ready":
            webReady = true
            if let j = sessionJSON() { r["session"] = j }
            if let p = pendingResult { r["result"] = p; pendingResult = nil }
            if let c = pendingJoin { r["join"] = c; pendingJoin = nil }
        case "shown": return [:]
        case "banner":
            bannerOn = (a["on"] as? Bool ?? false) && bannerAllowed
            if bannerOn, !ads.started { Task { await ads.start() } }
            return [:]
        case "haptic": haptic(a["kind"] as? String ?? ""); return [:]
        case "review": askReview(); return [:]
        case "open": openPage(a["page"] as? String ?? ""); return [:]
        case "share": share(a); return [:]
        case "invite": invite(a["code"] as? String ?? ""); return [:]
        case "exportCSV": exportCSV(); return [:]
        case "shareLog": shareLog(); return [:]
        case "seenTitle": s.seenTitle = true
        case "seenRules": s.seenRules = true
        case "select":
            let t = a["target"] as? String ?? ""
            if t == "co" { s.onShared = s.shared != nil } else if let w = World(rawValue: t), s.game.canPlay(w, owned: shop.owned) { s.game.current = w; s.onShared = false }
        case "startOver": if let w = World(rawValue: a["world"] as? String ?? "") { s.game.startOver(w) }
        case "start": r = await begin(minutes: (a["minutes"] as? NSNumber)?.intValue ?? 25)
        case "cancel": session.cancelCountdown(); ambient.stop()
        case "touch": session.touched(at: CGPoint(x: (a["x"] as? NSNumber)?.doubleValue ?? 0, y: (a["y"] as? NSNumber)?.doubleValue ?? 0))
        case "leaveDone": await leaveDone(a)
        case "gift": r = await gift()
        case "buy": r = await buy(a["id"] as? String ?? "")
        case "restore": if let e = await shop.restore() { r["error"] = e }
        case "reloadStore": await shop.load()
        case "toggle": if let k = a["key"] as? String { s.off[k] = !(s.off[k] ?? false) }
        case "setFx": if let k = a["fx"] as? String { s.fx = k }
        case "setAmb":
            s.amb = a["amb"] as? String ?? "none"
            if owns(.sounds) { ambient.play(Ambient.Kind(rawValue: s.amb) ?? .none, for: 3.5) }
        case "setting": setting(a["key"] as? String ?? "", a["on"] as? Bool ?? false)
        case "rename":
            if let t = a["text"] as? String {
                switch Shikona.encode(t) {
                case .success(let n): s.name = n
                case .failure(let p): return ["error": p.message]
                }
            } else {
                s.name = (s.name % Shikona.count + Int.random(in: 1..<Shikona.count)) % Shikona.count
            }
            resendRank()
        case "hideName": if let n = (a["key"] as? String).flatMap({ Int($0) }) { s.hidden = (s.hidden ?? []) + [n] }
        case "erase": await erase()
        case "rank": r = await rank((a["board"] as? NSNumber)?.intValue ?? 0)
        case "sharedCreate": r = await shared { try await self.islands.create(name: self.s.name) }
        case "sharedJoin": let c = a["code"] as? String ?? ""; r = await shared { try await self.islands.join(c, name: self.s.name) }
        case "sharedLeave": await leaveShared(&r)
        case "sharedRefresh": await flush(); await refreshShared()
        case "sharedSeen": s.seenEpoch = s.shared?.epoch ?? s.seenEpoch
        default: return [:]
        }
        save()
        r["state"] = snapshot()
        return r
    }

    private func begin(minutes: Int) async -> [String: Any] {
        guard session.session == nil else { return ["ok": false] }
        let m = min(100_000, max(1, minutes))
        var target: Target = .solo(s.game.current)
        if s.onShared, let code = s.shared?.code {
            // 開始の時刻はサーバーの時計で残すので、始めるときだけ通信が要る
            await flush()
            guard s.outbox.isEmpty else { return ["ok": false, "error": SharedIslands.Failure.offline.message] }
            do { take(try await islands.begin(code, planned: m, name: s.name)) } catch {
                return ["ok": false, "error": (error as? SharedIslands.Failure)?.message ?? SharedIslands.Failure.offline.message]
            }
            target = .shared(code: code)
        } else if s.game.isResting(s.game.current) || !s.game.canPlay(s.game.current, owned: shop.owned) {
            return ["ok": false, "error": "この島はいま育てられません。「島」から選び直してください。"]
        }
        s.lastMinutes = m
        s.breakUntil = nil
        Notices.planBreak(until: nil)
        save()
        await session.start(minutes: m, target: target, charmed: s.game.charm > 0)
        guard session.session != nil else { return ["ok": false] }
        playAmbient()
        planNotices()
        return ["ok": true, "session": sessionJSON() ?? [:]]
    }

    private func playAmbient() {
        guard owns(.sounds), let k = Ambient.Kind(rawValue: s.amb) else { return }
        ambient.play(k)
    }

    private func leaveDone(_ a: [String: Any]) async {
        let rest = a["rest"] as? Bool ?? false
        if let w = (a["world"] as? String).flatMap(World.init), s.game.canPlay(w, owned: shop.owned) { s.game.current = w }
        let today = Day(date: Date())
        if s.ads.interstitialDue(completions: s.game.completions, noAds: owns(.noAds), watchedReward: a["watched"] as? Bool ?? false,
                                 finishedIsland: a["finished"] as? Bool ?? false, today: today, config: config.ads), Ads.configured {
            if ads.started {
                if await ads.showInterstitial() { s.ads.didShow(today: today) }
            } else {
                Task { await ads.start() } // 初めてなら許可を聞いて、次の回に備える
            }
        }
        s.breakUntil = rest ? Date().addingTimeInterval(300) : nil
        Notices.planBreak(until: s.breakUntil)
    }

    private func gift() async -> [String: Any] {
        guard s.game.hasDecoLeft else { return [:] }
        if !owns(.noAds) {
            switch await ads.showRewarded() {
            case nil: return ["error": "いま動画を用意できません。あとでもう一度お試しください。"]
            case false?: return ["error": "最後まで見ると、飾りがもらえます。"]
            default: break
            }
        }
        return s.game.nextDeco().map { ["deco": $0.rawValue] } ?? [:]
    }

    private func buy(_ id: String) async -> [String: Any] {
        guard let g = Goods(rawValue: id), g != .charm || s.game.charm < GameState.charmLimit else { return [:] }
        switch await shop.buy(g) {
        case .bought:
            if g == .meteor || g == .tsunami { s.fx = String(g.rawValue.dropFirst(5)) }
            if g == .extra || g == .blackboard { s.off[g.rawValue] = false }
            if g == .noAds || g == .all { bannerOn = false }
            if g == .goldName || g == .all { resendRank() }
            return ["ok": true]
        case .pending: return ["pending": true]
        case .cancelled: return [:]
        case .failed(let m): return ["error": m]
        }
    }

    private func addCharm() {
        s.game.charm += 1
        CharmBox.charm.set(s.game.charm)
        save()
    }

    private func setting(_ k: String, _ on: Bool) {
        switch k {
        case "sound": s.sound = on
        case "haptics": s.haptics = on
        case "join":
            s.join = on
            if on { resendRank() } else { Task { await ranking.submit(0, to: .alive, context: 0) } }
        case "notifyStreak": s.notifyStreak = on
        case "notifyWeekly": s.notifyWeekly = on
        default: return
        }
        planNotices()
    }

    /// 画面に出す名前。見えなくしたものは、おまかせの名前に置きかえる
    private func shown(_ n: Int) -> String { Shikona.name(s.hidden?.contains(n) == true ? n % Shikona.count : n) }

    private func rank(_ b: Int) async -> [String: Any] {
        if Date() < Ranking.opens { return Self.page("notYet") }
        switch await ranking.load(b == 0 ? .alive : .lost, myName: s.name, gold: owns(.goldName)) {
        case .signedOut: return Self.page("signedOut")
        case .failed: return Self.page("failed")
        case .ok(let rows, let me):
            func j(_ r: Ranking.Row) -> [String: Any] { ["rank": r.rank, "name": shown(r.name), "key": String(r.name), "gold": r.gold, "minutes": r.minutes, "me": r.me] }
            var o: [String: Any] = ["rows": rows.map(j)]
            if let me { o["me"] = j(me) }
            return Self.page("ok").merging(o) { $1 }
        }
    }

    /// 「state」はアプリの状態に使うので、番付の様子は「status」で渡す
    private static func page(_ s: String) -> [String: Any] { ["status": s, "rows": [Any](), "me": NSNull()] }

    private func shared(_ f: () async throws -> SharedIsland) async -> [String: Any] {
        do { take(try await f()); return [:] } catch {
            return ["error": (error as? SharedIslands.Failure)?.message ?? SharedIslands.Failure.offline.message]
        }
    }

    private func leaveShared(_ r: inout [String: Any]) async {
        guard let code = s.shared?.code else { return }
        await flush()
        do { try await islands.leave(code); dropShared() } catch {
            r["error"] = (error as? SharedIslands.Failure)?.message ?? SharedIslands.Failure.offline.message
        }
    }

    private func erase() async {
        if let code = s.shared?.code { try? await islands.leave(code) }
        if s.game.alive > 0 { await ranking.submit(0, to: .alive, context: 0) }
        islands.forgetLogin()
        var n = Saved()
        n.seenTitle = true
        s = n
        CharmBox.charm.set(0)
        CharmBox.cheer.set(0)
        JudgeLog.shared.clear()
        Notices.clearAll()
        planNotices()
    }

    // MARK: 画面に渡す写し

    private func owns(_ g: Goods) -> Bool { shop.owned.has(g) }
    private var bannerAllowed: Bool { Ads.bannerUnit != nil && s.ads.bannerAllowed(completions: s.game.completions, noAds: owns(.noAds), config: config.ads) }

    private func save() { s.write() }
    func push() { emit?(["type": "state", "state": snapshot()]) }

    func snapshot() -> [String: Any] {
        let g = s.game, today = Day(date: Date()), cal = JapaneseCalendar.shared
        var decos = owns(.decorations) ? Deco.allCases.map(\.rawValue) : g.decos.map(\.rawValue)
        if s.flag { decos.append("flag") }
        var o: [String: Any] = [
            "target": s.onShared && s.shared != nil ? "co" : g.current.rawValue,
            "worlds": Dictionary(uniqueKeysWithValues: World.allCases.map { w -> (String, Any) in
                (w.rawValue, ["minutes": g.minutes(of: w), "goal": w.goal, "clears": g.clears[w.rawValue] ?? 0, "open": g.canPlay(w, owned: shop.owned),
                              "product": w.product?.rawValue ?? NSNull()] as [String: Any])
            }),
            "alive": g.alive, "total": g.total, "best": g.best, "deaths": g.deaths, "completions": g.completions,
            "today": g.studied(on: today), "week": g.studied(last: 7, endingAt: today), "streak": g.streak(today: today),
            "days": (0..<7).map { i -> [String: Any] in let d = today.adding(i - 6); return ["label": cal.day(d), "minutes": g.studied(on: d)] },
            "months": cal.months(g.days, endingAt: today), "years": cal.years(g.days),
            "own": Dictionary(uniqueKeysWithValues: Goods.allCases.filter { owns($0) }.map { ($0.rawValue, true) }),
            "products": Dictionary(uniqueKeysWithValues: shop.products.map { k, p -> (String, Any) in
                (k.rawValue, ["price": p.displayPrice, "show": k.contents.isEmpty || shop.owned.offersBundle(k, price: shop.price),
                              "saving": shop.saving(k) ?? NSNull()] as [String: Any])
            }),
            "store": shop.state.rawValue, "charm": g.charm, "cheer": CharmBox.cheer.count, "charmSale": config.charmSale, "decos": decos, "off": s.off, "fx": s.fx, "amb": s.amb,
            "name": Shikona.name(s.name), "ownName": s.name >= Shikona.count, "sound": s.sound, "haptics": s.haptics, "join": s.join, "notifyStreak": s.notifyStreak, "notifyWeekly": s.notifyWeekly,
            "seenTitle": s.seenTitle, "seenRules": s.seenRules, "banner": bannerAllowed,
            "rewardReady": ads.rewardOffered, "breakUntil": (s.breakUntil?.timeIntervalSince1970 ?? 0) * 1000, "lastMinutes": s.lastMinutes,
            "shared": NSNull(),
        ]
        if let i = s.shared { o["shared"] = sharedJSON(i, today) }
        return o
    }

    private func sharedJSON(_ i: SharedIsland, _ today: Day) -> [String: Any] {
        let me = islands.uid ?? ""
        func date(_ d: Date) -> String { let v = Day(date: d).value; return "\(v / 10000)年\(v / 100 % 100)月\(v % 100)日" }
        let members = i.members.keys.sorted { ($0 == me ? 0 : 1, $0) < ($1 == me ? 0 : 1, $1) }.map { k -> [String: Any] in
            ["name": k == me ? Shikona.name(s.name) : shown(i.members[k]!.name), "me": k == me, "today": i.today(of: k, on: today), "minutes": i.minutes(of: k)]
        }
        var o: [String: Any] = ["code": i.code, "minutes": i.minutes, "goal": SharedIsland.goal, "members": members, "note": s.sharedNote ?? NSNull(), "last": NSNull(), "news": NSNull()]
        if let l = i.last {
            let j: [String: Any] = ["name": shown(l.name), "cause": l.cause, "minutes": l.minutes, "date": date(l.at)]
            o["last"] = j
            if i.epoch > s.seenEpoch, l.uid != me { o["news"] = j }
        }
        return o
    }

    // MARK: 端末の機能

    private func planNotices() {
        let t = Day(date: Date())
        Notices.planStreak(on: s.notifyStreak && session.session == nil, streak: s.game.streak(today: t), studiedToday: s.game.studied(on: t) > 0, today: t)
        Notices.planWeekly(on: s.notifyWeekly && s.join && s.game.completions > 0)
    }

    private func haptic(_ k: String) {
        guard s.haptics else { return }
        switch k {
        case "doom":
            for i in 0..<4 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.09) { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() } }
        case "stamp": UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        case "done": UINotificationFeedbackGenerator().notificationOccurred(.success)
        default: break
        }
    }

    /// 3回目の完走のあとに1回だけ
    private func askReview() {
        guard s.game.completions >= 3, !s.reviewAsked, let scene = UIApplication.shared.activeScene else { return }
        s.reviewAsked = true
        save()
        AppStore.requestReview(in: scene)
    }

    private func openPage(_ p: String) {
        guard ["privacy", "contact"].contains(p) else { return }
        UIApplication.shared.open(URL(string: "https://koshinstudio.com/metsubou/\(p)/")!)
    }

    private func share(_ a: [String: Any]) {
        guard let u = a["image"] as? String, let i = u.range(of: "base64,"), let d = Data(base64Encoded: String(u[i.upperBound...])), let img = UIImage(data: d) else { return }
        present([img, "\(a["text"] as? String ?? "") #触ったら滅亡\nhttps://koshinstudio.com/metsubou/"])
    }

    private func invite(_ code: String) {
        present(["『触ったら滅亡』で、共同の島を一緒に育てよう。だれか1人がスマホを触ると、全員ぶん滅亡する。\n合言葉 \(code.prefix(4)) \(code.suffix(4))\nhttps://koshinstudio.com/metsubou/join/?c=\(code)"])
    }

    private func exportCSV() {
        guard owns(.details) else { return }
        let rows = s.game.days.sorted { $0.key < $1.key }.map { String(format: "%04d-%02d-%02d,%d", $0.key / 10000, $0.key / 100 % 100, $0.key % 100, $0.value) }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("集中の記録.csv")
        try? ("\u{FEFF}日付,分\n" + rows.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
        present([url])
    }

    /// 「触っていないのに滅亡した」という問い合わせで、理由を確かめるための記録
    private func shareLog() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("判定の記録.txt")
        try? JudgeLog.shared.text.write(to: url, atomically: true, encoding: .utf8)
        present([url])
    }

    private func present(_ items: [Any]) {
        guard let top = UIApplication.shared.topViewController else { return }
        top.present(UIActivityViewController(activityItems: items, applicationActivities: nil), animated: true)
    }
}

/// 記録の画面に出す日付と月のまとめ
struct JapaneseCalendar {
    static let shared = JapaneseCalendar()
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return c
    }()

    func day(_ d: Day) -> String { "\(d.value % 100) \(["日", "月", "火", "水", "木", "金", "土"][calendar.component(.weekday, from: d.date) - 1])" }

    func months(_ days: [Int: Int], endingAt t: Day) -> [[String: Any]] {
        (0..<6).map { i in
            let n = t.value / 10000 * 12 + (t.value / 100 % 100 - 1) - 5 + i, key = n / 12 * 100 + n % 12 + 1
            return ["label": "\(n % 12 + 1)月", "minutes": days.filter { $0.key / 100 == key }.values.reduce(0, +)]
        }
    }
    func years(_ days: [Int: Int]) -> [[String: Any]] {
        Dictionary(grouping: days, by: { $0.key / 10000 }).sorted { $0.key > $1.key }.map { ["year": $0.key, "minutes": $0.value.map(\.value).reduce(0, +)] }
    }
}
