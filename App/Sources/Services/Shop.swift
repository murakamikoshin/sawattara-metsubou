import MetsubouCore
import StoreKit

typealias Goods = MetsubouCore.Product

/// 購入。買い切りは Transaction.currentEntitlements から毎回作り直し、お守りだけは個数を自分で持つ。
@MainActor
final class Shop {
    enum State: String { case loading, ready, failed }
    enum BuyResult { case bought, pending, cancelled, failed(String) }

    private(set) var state: State = .loading
    private(set) var products: [Goods: StoreKit.Product] = [:]
    private(set) var owned: Ownership
    /// 値段や持ち物が変わった
    var onChange: (() -> Void)?
    /// お守りが買えた。保存を終えてから戻ること
    var onCharm: (() -> Void)?
    /// 応援してもらった
    var onCheer: (() -> Void)?

    private var updates: Task<Void, Never>?
    private static let ownedKey = "shop.owned", doneKey = "shop.consumed"

    init() {
        // 起動してすぐ画面に出せるように、前回の持ち物から始める
        let saved = UserDefaults.standard.stringArray(forKey: Self.ownedKey) ?? []
        owned = Ownership(Set(saved.compactMap(Goods.init(rawValue:))))
    }

    func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await r in Transaction.updates { await self?.settle(r) }
        }
        Task {
            for await r in Transaction.unfinished { await settle(r) }
            await refreshOwned()
            await load()
        }
    }

    func load() async {
        if products.isEmpty { state = .loading; onChange?() }
        let list = (try? await StoreKit.Product.products(for: Goods.allCases.map(\.id))) ?? []
        if !list.isEmpty {
            products = Dictionary(uniqueKeysWithValues: list.compactMap { p in Goods(id: p.id).map { ($0, p) } })
        }
        state = products.isEmpty ? .failed : .ready
        onChange?()
    }

    func price(_ g: Goods) -> Decimal? { products[g]?.price }

    func saving(_ g: Goods) -> String? {
        guard let p = products[g], owned.offersBundle(g, price: price) else { return nil }
        let rest = g.contents.filter { !owned.has($0) }.compactMap(price).reduce(0, +)
        return (rest - p.price).formatted(p.priceFormatStyle)
    }

    func buy(_ g: Goods) async -> BuyResult {
        if products[g] == nil { await load() }
        guard let p = products[g] else { return .failed("いま商品を読み込めません。通信を確かめて、もう一度お試しください。") }
        do {
            switch try await p.purchase() {
            case .success(let r):
                guard case .verified = r else { return .failed("購入を確認できませんでした。") }
                await settle(r)
                return .bought
            case .pending: return .pending
            case .userCancelled: return .cancelled
            @unknown default: return .cancelled
            }
        } catch {
            return .failed("購入できませんでした。もう一度お試しください。")
        }
    }

    func restore() async -> String? {
        do { try await AppStore.sync() } catch StoreKitError.userCancelled { return "復元をやめました。" } catch { return "いま確認できません。通信を確かめて、もう一度お試しください。" }
        await refreshOwned()
        return nil
    }

    private func settle(_ r: VerificationResult<Transaction>) async {
        guard case .verified(let t) = r, let g = Goods(id: t.productID) else { return }
        if g.isConsumable {
            // 保存 → 済みの印 → finish の順。途中で落ちても、二重に渡したり渡し忘れたりしない
            var done = UserDefaults.standard.stringArray(forKey: Self.doneKey) ?? []
            let id = String(t.id)
            if !done.contains(id), t.revocationDate == nil {
                if g == .charm { onCharm?() } else if g == .tip { onCheer?() }
                done.append(id)
                UserDefaults.standard.set(Array(done.suffix(200)), forKey: Self.doneKey)
            }
            await t.finish()
            onChange?()
        } else {
            if t.revocationDate == nil { set(owned.bought.union([g])) }
            await t.finish()
            await refreshOwned()
        }
    }

    private func refreshOwned() async {
        var now = Set<Goods>()
        for await r in Transaction.currentEntitlements {
            if case .verified(let t) = r, t.revocationDate == nil, let g = Goods(id: t.productID) { now.insert(g) }
        }
        set(now)
    }

    private func set(_ s: Set<Goods>) {
        let next = Ownership(s)
        guard next != owned else { return }
        owned = next
        UserDefaults.standard.set(next.bought.map(\.rawValue), forKey: Self.ownedKey)
        onChange?()
    }
}
