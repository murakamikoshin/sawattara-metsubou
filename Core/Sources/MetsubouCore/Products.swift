import Foundation

public enum Product: String, Codable, CaseIterable, Sendable {
    case all, islands
    case noAds = "noads"
    case islandSakura = "island.sakura", islandCandy = "island.candy", islandVolcano = "island.volcano", islandDesert = "island.desert"
    case meteor = "doom.meteor", tsunami = "doom.tsunami"
    case extra, blackboard, sounds
    case goldName = "goldname"
    case decorations
    case details
    case charm, tip

    public static let prefix = "com.koshin.metsubou."
    public var id: String { Self.prefix + rawValue }
    public init?(id: String) {
        guard id.hasPrefix(Self.prefix) else { return nil }
        self.init(rawValue: String(id.dropFirst(Self.prefix.count)))
    }

    public var isConsumable: Bool { self == .charm || self == .tip }
    public static let islandSet: [Product] = [.islandSakura, .islandCandy, .islandVolcano, .islandDesert]
    /// 「全部入り」に含まれるもの(お守りと応援、まとめ売り自身は含まない)
    public static let everything: [Product] = allCases.filter { !$0.isConsumable && $0 != .all && $0 != .islands }

    public var contents: [Product] {
        switch self {
        case .all: Self.everything
        case .islands: Self.islandSet
        default: []
        }
    }
}

/// 買い切りの持ち物。「使えるか」を答えるのは has だけ。
public struct Ownership: Codable, Equatable, Sendable {
    public var bought: Set<Product>
    public init(_ b: Set<Product> = []) { bought = b.filter { !$0.isConsumable } }

    public func has(_ p: Product) -> Bool {
        if p.isConsumable { return false }
        if bought.contains(p) || (bought.contains(.all) && p != .all) { return true }
        return bought.contains(.islands) && Product.islandSet.contains(p)
    }

    /// まとめ売りを見せてよいか。残りをばらで買うほうが安い人には見せない。
    public func offersBundle(_ b: Product, price: (Product) -> Decimal?) -> Bool {
        guard !b.contents.isEmpty, !has(b), let own = price(b) else { return false }
        let rest = b.contents.filter { !has($0) }
        let prices = rest.compactMap(price)
        guard prices.count == rest.count else { return false }
        return prices.reduce(0, +) > own
    }
}
