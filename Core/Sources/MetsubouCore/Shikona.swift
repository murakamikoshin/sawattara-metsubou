/// しこ名は選ぶだけ。番号を番付の context と共同の島に入れる。並びは Web/src/names.js と同じで、変えてはいけない。
public enum Shikona {
    public static let first = ["眠い", "無口な", "はやい", "静かな", "固い", "遠い", "まじめな", "のんきな", "赤い", "青い", "小さな", "速い"]
    public static let second = ["机", "灯台", "ヤシ", "汽車", "港", "石垣", "煙突", "羊", "船長", "屋根", "大工", "えんぴつ"]
    public static let count = first.count * second.count

    public static func name(_ i: Int) -> String {
        let k = ((i % count) + count) % count
        return first[k / second.count] + second[k % second.count]
    }

    /// 番付の点数に付ける番号。0 は「名前なし」なので1から数える
    public static func context(name: Int, gold: Bool) -> Int { (name + 1) | (gold ? 1 << 12 : 0) }
    public static func decode(_ c: Int) -> (name: Int, gold: Bool)? {
        let n = (c & 0xFFF) - 1
        guard (0..<count).contains(n) else { return nil }
        return (n, c & (1 << 12) != 0)
    }
}
