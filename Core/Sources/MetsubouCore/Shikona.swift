import Foundation

/// 番付と共同の島に出す名前。自分で決めた8文字までの名前か、おまかせの名前。
/// サーバーを持たずに済むように、名前そのものを1つの整数に詰めて、番付の context に入れる。
/// 0..<144 はおまかせの番号(並びは Web/src/names.js と同じ)。144 以上は自分で決めた名前。文字の並びを変えると、ほかの人の表示が変わる。
public enum Shikona {
    public static let first = ["眠い", "無口な", "はやい", "静かな", "固い", "遠い", "まじめな", "のんきな", "赤い", "青い", "小さな", "速い"]
    public static let second = ["机", "灯台", "ヤシ", "汽車", "港", "石垣", "煙突", "羊", "船長", "屋根", "大工", "えんぴつ"]
    public static let count = first.count * second.count
    public static let limit = 8

    static let letters: [Character] = Array(
        "ぁあぃいぅうぇえぉおかがきぎくぐけげこごさざしじすずせぜそぞただちぢっつづてでとどなにぬねのはばぱひびぴふぶぷへべぺほぼぽまみむめもゃやゅゆょよらりるれろわをんゔ"
        + "ァアィイゥウェエォオカガキギクグケゲコゴサザシジスズセゼソゾタダチヂッツヅテデトドナニヌネノハバパヒビピフブプヘベペホボポマミムメモャヤュユョヨラリルレロワヲンヴ"
        + "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789ー・!?☆♪")
    private static let index = Dictionary(uniqueKeysWithValues: letters.enumerated().map { ($1, $0 + 1) })

    public enum Problem: Error, Equatable {
        case empty, tooLong, badLetter, notAllowed
        public var message: String {
            switch self {
            case .empty: "名前を入れてください。"
            case .tooLong: "8文字までにしてください。"
            case .badLetter: "使えるのは、ひらがな・カタカナ・英数字です。漢字と絵文字は使えません。"
            case .notAllowed: "この名前は使えません。別の名前にしてください。"
            }
        }
    }

    /// 入力された文字を番号にする
    public static func encode(_ raw: String) -> Swift.Result<Int, Problem> {
        let t = raw.precomposedStringWithCompatibilityMapping.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return .failure(.empty) }
        guard t.count <= limit else { return .failure(.tooLong) }
        var n = 0
        for c in t.reversed() {
            guard let i = index[c] else { return .failure(.badLetter) }
            n = n * (letters.count + 1) + i
        }
        guard isClean(t) else { return .failure(.notAllowed) }
        return .success(count + n)
    }

    public static func name(_ i: Int) -> String {
        if let t = custom(i), isClean(t) { return t }
        let k = ((i % count) + count) % count
        return first[k / second.count] + second[k % second.count]
    }

    /// 自分で決めた名前なら、その文字。壊れた番号なら nil
    static func custom(_ i: Int) -> String? {
        guard i >= count else { return nil }
        var n = i - count, t = ""
        while n > 0 {
            let d = n % (letters.count + 1)
            guard d > 0, t.count < limit else { return nil }
            t.append(letters[d - 1])
            n /= letters.count + 1
        }
        return t.isEmpty ? nil : t
    }

    /// 番付の点数に付ける番号。0 は「名前なし」なので1から数え、金の名前は符号で表す
    public static func context(name: Int, gold: Bool) -> Int { gold ? -(name + 1) : name + 1 }
    public static func decode(_ c: Int) -> (name: Int, gold: Bool)? {
        guard c != 0, c != .min else { return nil }
        let n = abs(c) - 1
        guard n < count || custom(n) != nil else { return nil }
        return (n, c < 0)
    }

    // MARK: 使えない名前

    private static let words = ["ちんこ", "ちんぽ", "ちんちん", "まんこ", "おまんこ", "せっくす", "れいぷ", "きちがい", "ころす", "ころして", "しねよ", "しねしね", "じさつ", "やりまん", "おっぱい",
                                "fuck", "sex", "porn", "rape", "nazi", "nigger", "nigga", "shit", "bitch", "cunt", "penis"]
    /// 書き方を変えただけのものも弾く(カタカナ、大文字、間の記号)
    static func isClean(_ t: String) -> Bool {
        let kana = String(String.UnicodeScalarView(t.unicodeScalars.map { (0x30A1...0x30F4).contains($0.value) ? Unicode.Scalar($0.value - 0x60)! : $0 }))
        let k = kana.lowercased().filter { !"ー・!?☆♪".contains($0) }
        return k != "しね" && !words.contains { k.contains($0) }
    }
}
