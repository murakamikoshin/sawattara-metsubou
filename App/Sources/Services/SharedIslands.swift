import Foundation
import MetsubouCore

/// 共同の島のサーバー(Firestore の無料プラン)。SDKは使わず、REST で読み書きする。
/// 1回の集中で、始めに1回・終わりに1回しか書かない。常時接続はしない。
@MainActor
final class SharedIslands {
    enum Failure: Error {
        case unavailable, offline, crowded, notFound, full, rejected
        var message: String {
            switch self {
            case .unavailable: "共同の島は、いま使えません。"
            case .offline: "通信できませんでした。電波の良い所で、もう一度お試しください。"
            case .crowded: "共同の島がいま混み合っています。時間をおいて、もう一度お試しください。"
            case .notFound: "その合言葉の島は見つかりません。"
            case .full: "この島はもう5人います。"
            case .rejected: "島に反映できませんでした。もう一度お試しください。"
            }
        }
    }

    private let key = Bundle.main.object(forInfoDictionaryKey: "FirebaseAPIKey") as? String ?? ""
    private let project = Bundle.main.object(forInfoDictionaryKey: "FirebaseProjectID") as? String ?? ""
    var available: Bool { !key.isEmpty && !project.isEmpty }

    private struct Login: Codable { var uid: String; var refresh: String }
    private var login: Login? {
        get { UserDefaults.standard.data(forKey: "shared.login").flatMap { try? JSONDecoder().decode(Login.self, from: $0) } }
        set { UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "shared.login") }
    }
    private var token: (value: String, until: Date)?
    var uid: String? { login?.uid }

    // MARK: 操作

    func fetch(_ code: String) async throws -> SharedIsland {
        try await read(code).island
    }

    func create(name: Int) async throws -> SharedIsland {
        for _ in 0..<5 {
            let code = String(format: "%08d", Int.random(in: 0..<100_000_000))
            let me = try await signIn().uid
            let s = SharedIsland(code: code, members: [me: .init(name: name)], active: Date())
            do {
                try await commit(code, fields: ["v": int(1), "minutes": int(0), "epoch": int(0), "members": map([me: member(s.members[me]!)]), "sessions": map([:])],
                                 mask: nil, serverTimes: ["active"], guardWith: ["exists": false])
                return s
            } catch Failure.rejected { continue } // 同じ合言葉がもうあった
        }
        throw Failure.rejected
    }

    func join(_ code: String, name: Int) async throws -> SharedIsland {
        try await change(code) { s, me in
            if s.members[me] == nil, s.members.count >= SharedIsland.maxMembers { throw Failure.full }
            if s.members[me] != nil { return nil }
            var n = s
            n.members[me] = .init(name: name, epoch: s.epoch)
            return (n, ["members.\(q(me))": member(n.members[me]!)], [], [])
        }
    }

    func leave(_ code: String) async throws {
        do {
            _ = try await change(code) { s, me in
                guard s.members[me] != nil else { return nil }
                var n = s
                n.members[me] = nil
                return (n, [:], ["members.\(q(me))", "sessions.\(q(me))"], [])
            }
        } catch Failure.notFound { return }
    }

    /// 始めた時刻をサーバーの時計で残す
    func begin(_ code: String, planned: Int, name: Int) async throws -> SharedIsland {
        try await change(code) { s, me in
            guard s.members[me] != nil else { throw Failure.notFound }
            return (s, ["sessions.\(q(me)).p": int(planned)], [], ["sessions.\(q(me)).s"])
        }
    }

    func finish(_ code: String, minutes: Int, name: Int, day: Day) async throws -> SharedIsland {
        try await change(code) { s, me in
            guard s.members[me] != nil else { throw Failure.notFound }
            let n = s.adding(minutes, by: me, name: name, on: day)
            return (n, ["minutes": int(n.minutes), "members.\(q(me))": member(n.members[me]!)], ["sessions.\(q(me))"], ["active"])
        }
    }

    func doom(_ code: String, cause: String, name: Int) async throws -> SharedIsland {
        try await change(code) { s, me in
            guard s.members[me] != nil else { throw Failure.notFound }
            var n = s
            n.minutes = 0
            n.epoch += 1
            n.last = .init(uid: me, name: name, cause: cause, minutes: s.minutes, at: Date())
            return (n, ["minutes": int(0), "epoch": int(n.epoch), "last.u": str(me), "last.n": int(name), "last.c": str(cause), "last.m": int(s.minutes)],
                    ["sessions.\(q(me))"], ["last.at", "active"])
        }
    }

    func forgetLogin() { login = nil; token = nil }

    // MARK: 読んで、直して、書く。途中でほかの人が書いていたら読み直す

    private typealias Edit = (island: SharedIsland, fields: [String: Any], deletes: [String], serverTimes: [String])

    private func change(_ code: String, _ make: (SharedIsland, String) throws -> Edit?) async throws -> SharedIsland {
        let me = try await signIn().uid
        for _ in 0..<3 {
            let (s, version) = try await read(code)
            guard let e = try make(s, me) else { return s }
            do {
                try await commit(code, fields: e.fields, mask: Array(e.fields.keys) + e.deletes, serverTimes: e.serverTimes, guardWith: ["updateTime": version])
                return e.island
            } catch Failure.rejected { continue }
        }
        throw Failure.rejected
    }

    // MARK: 通信

    private func signIn() async throws -> (uid: String, token: String) {
        guard available else { throw Failure.unavailable }
        if let l = login, let t = token, t.until > Date() { return (l.uid, t.value) }
        if let l = login {
            do {
                let j = try await send("https://securetoken.googleapis.com/v1/token?key=\(key)", body: ["grant_type": "refresh_token", "refresh_token": l.refresh], token: nil)
                guard let t = j["id_token"] as? String, let r = j["refresh_token"] as? String else { throw Failure.rejected }
                token = (t, Date().addingTimeInterval(50 * 60))
                login = Login(uid: l.uid, refresh: r)
                return (l.uid, t)
            } catch Failure.rejected { /* 登録が消えていたら作り直す */ }
        }
        let j = try await send("https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=\(key)", body: ["returnSecureToken": true], token: nil)
        guard let t = j["idToken"] as? String, let r = j["refreshToken"] as? String, let u = j["localId"] as? String else { throw Failure.rejected }
        token = (t, Date().addingTimeInterval(50 * 60))
        login = Login(uid: u, refresh: r)
        return (u, t)
    }

    private var root: String { "projects/\(project)/databases/(default)/documents" }

    private func read(_ code: String) async throws -> (island: SharedIsland, version: String) {
        guard SharedIsland.isCode(code) else { throw Failure.notFound }
        let t = try await signIn().token
        let j = try await send("https://firestore.googleapis.com/v1/\(root)/islands/\(code)", body: nil, token: t)
        guard let f = j["fields"] as? [String: Any], let v = j["updateTime"] as? String else { throw Failure.notFound }
        var members: [String: SharedIsland.Member] = [:]
        for (k, m) in dict(f["members"]) {
            let d = dict(m)
            members[k] = .init(name: num(d["n"]), minutes: num(d["m"]), epoch: num(d["e"]), day: num(d["d"]), today: num(d["t"]))
        }
        var last: SharedIsland.Doom?
        let l = dict(f["last"])
        if let u = text(l["u"]) { last = .init(uid: u, name: num(l["n"]), cause: text(l["c"]) ?? "touched", minutes: num(l["m"]), at: time(l["at"])) }
        return (SharedIsland(code: code, minutes: num(f["minutes"]), epoch: num(f["epoch"]), members: members, last: last, active: time(f["active"])), v)
    }

    private func commit(_ code: String, fields: [String: Any], mask: [String]?, serverTimes: [String], guardWith: [String: Any]) async throws {
        let t = try await signIn().token
        var write: [String: Any] = ["update": ["name": "\(root)/islands/\(code)", "fields": nest(fields)], "currentDocument": guardWith]
        if let mask { write["updateMask"] = ["fieldPaths": mask] }
        if !serverTimes.isEmpty { write["updateTransforms"] = serverTimes.map { ["fieldPath": $0, "setToServerValue": "REQUEST_TIME"] } }
        _ = try await send("https://firestore.googleapis.com/v1/\(root):commit", body: ["writes": [write]], token: t)
    }

    private func send(_ url: String, body: [String: Any]?, token: String?) async throws -> [String: Any] {
        var r = URLRequest(url: URL(string: url)!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        r.setValue(Bundle.main.bundleIdentifier, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        if let token { r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            r.httpMethod = "POST"
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let d: Data, res: URLResponse
        do { (d, res) = try await URLSession.shared.data(for: r) } catch { throw Failure.offline }
        let code = (res as? HTTPURLResponse)?.statusCode ?? 0
        switch code {
        case 200..<300: return (try? JSONSerialization.jsonObject(with: d) as? [String: Any]) ?? [:]
        case 404: throw Failure.notFound
        case 429: throw Failure.crowded
        case 500...: throw Failure.offline
        default: throw Failure.rejected
        }
    }

    // MARK: Firestore の値の形

    private func q(_ uid: String) -> String { "`\(uid)`" }
    private func int(_ v: Int) -> Any { ["integerValue": String(v)] }
    private func str(_ v: String) -> Any { ["stringValue": v] }
    private func map(_ v: [String: Any]) -> Any { ["mapValue": ["fields": v]] }
    private func member(_ m: SharedIsland.Member) -> Any { map(["n": int(m.name), "m": int(m.minutes), "e": int(m.epoch), "d": int(m.day), "t": int(m.today)]) }

    /// "members.`uid`" のような道筋を、入れ子の値に直す
    private func nest(_ flat: [String: Any]) -> [String: Any] {
        var out: [String: Any] = [:]
        for (path, v) in flat {
            let parts = path.split(separator: ".").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "`")) }
            out = put(v, at: parts[...], in: out)
        }
        return out
    }
    private func put(_ v: Any, at p: ArraySlice<String>, in o: [String: Any]) -> [String: Any] {
        var o = o
        guard let head = p.first else { return o }
        o[head] = p.count == 1 ? v : map(put(v, at: p.dropFirst(), in: dict(o[head])))
        return o
    }
    private func dict(_ v: Any?) -> [String: Any] { ((v as? [String: Any])?["mapValue"] as? [String: Any])?["fields"] as? [String: Any] ?? [:] }
    private func num(_ v: Any?) -> Int { ((v as? [String: Any])?["integerValue"] as? String).flatMap(Int.init) ?? 0 }
    private func text(_ v: Any?) -> String? { (v as? [String: Any])?["stringValue"] as? String }
    private func time(_ v: Any?) -> Date {
        guard let s = (v as? [String: Any])?["timestampValue"] as? String else { return Date() }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s) ?? ISO8601DateFormatter().date(from: s) ?? Date()
    }
}
