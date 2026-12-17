import Foundation

// あいぞめ広げの決まり（scripts/sim/rules.py と同じ。テストで突き合わせる）。
// 布はマスの並び。下染めの色（0〜4）か、絞り（-1。縛った所で染まらない）。
// 左上（0 番）から染みが始まる。壺を選ぶと染み全体がその色になり、となりの同じ色のマスへ広がる。
// 同じ色を続けて選ぶと、染みが 1 段濃くなる（3 段まで）。媒染は、染みの外の色を 1 つずつずらす（手数は使わない）。

/// StageData に書かれた 1 枚の種
struct Seed: Sendable {
    let cols: Int
    let rows: Int
    let colors: Int
    let limit: Int
    let mordants: Int
    let grid: String
    let solution: String
    /// 「いちばん多い色を選ぶだけの人」の星（Python で数えた値）
    let naiveStars: Int
    /// 「2 手先まで読む人」の星
    let readerStars: Int
}

enum Move: Hashable, Sendable {
    case dye(Int)
    case mordant

    static func parse(_ s: String) -> [Move] {
        s.compactMap { ch in
            if ch == "m" { return .mordant }
            if let d = ch.wholeNumberValue { return .dye(d) }
            return nil
        }
    }
}

/// 1 枚の布（お題）
struct Cloth: Sendable, Identifiable {
    static let maxDepth = 3
    /// 星 2 に要る、お手本の濃さと合うマスの割合
    static let matchGoal = 0.8

    let id: Int
    let name: String
    let nameEN: String
    let cols: Int
    let rows: Int
    let colors: Int
    let limit: Int
    let mordants: Int
    /// 下染めの色。-1 は絞り
    let cells: [Int]
    let neighbors: [[Int]]
    let dyeable: Int
    let solution: [Move]
    let naiveStars: Int
    let readerStars: Int
    /// お手本の濃さ（解き手の手順で染めたときの濃さ。絞りは 0）
    private(set) var target: [Int] = []
    /// お手本の色（解き手の手順の最後の色）
    private(set) var targetColor = 0

    var isDaily: Bool { id >= 1000 }
    var count: Int { cols * rows }
    var hasBound: Bool { cells.contains(-1) }
    /// お手本に濃い所がある（同じ色を重ねる布）
    var hasDeep: Bool { target.contains { $0 >= 2 } }

    init(id: Int, name: String, nameEN: String, seed: Seed) {
        self.id = id
        self.name = name
        self.nameEN = nameEN
        cols = seed.cols
        rows = seed.rows
        colors = seed.colors
        limit = seed.limit
        mordants = seed.mordants
        cells = seed.grid.map { $0 == "x" ? -1 : ($0.wholeNumberValue ?? 0) }
        var nb: [[Int]] = []
        for i in 0..<(seed.cols * seed.rows) {
            let r = i / seed.cols, c = i % seed.cols
            var l: [Int] = []
            if r > 0 { l.append(i - seed.cols) }
            if c > 0 { l.append(i - 1) }
            if c < seed.cols - 1 { l.append(i + 1) }
            if r < seed.rows - 1 { l.append(i + seed.cols) }
            nb.append(l)
        }
        neighbors = nb
        dyeable = cells.filter { $0 >= 0 }.count
        solution = Move.parse(seed.solution)
        naiveStars = seed.naiveStars
        readerStars = seed.readerStars
        let done = Players.play(self, solution)
        target = done.state.depth
        targetColor = done.state.cur
    }

    func isBound(_ i: Int) -> Bool { cells[i] < 0 }
}

/// 染めている途中の状態（もどす用に丸ごと残せる）
struct DyeState: Equatable, Sendable {
    /// いまの色（染みの中は cur、絞りは -1）
    var color: [Int]
    var stain: [Bool]
    /// 濃さ（0＝まだ。染みの中は 1〜3）
    var depth: [Int]
    var cur: Int
    var moves = 0
    var mordantsUsed = 0
    var count = 0
}

/// 1 枚を染める決まり
struct Dyeing: Sendable {
    let cloth: Cloth
    private(set) var state: DyeState

    init(cloth: Cloth) {
        self.cloth = cloth
        var s = DyeState(color: cloth.cells, stain: Array(repeating: false, count: cloth.count),
                         depth: Array(repeating: 0, count: cloth.count), cur: cloth.cells[0])
        s.stain[0] = true
        s.depth[0] = 1
        s.count = 1
        state = s
        _ = absorb()
    }

    init(cloth: Cloth, state: DyeState) {
        self.cloth = cloth
        self.state = state
    }

    var finished: Bool { state.count == cloth.dyeable }
    var isOver: Bool { finished || state.moves >= cloth.limit }
    var movesLeft: Int { max(0, cloth.limit - state.moves) }
    var mordantsLeft: Int { max(0, cloth.mordants - state.mordantsUsed) }
    var canMordant: Bool { state.mordantsUsed < cloth.mordants && !isOver }
    var dried: Bool { isOver && !finished }
    var remaining: Int { cloth.dyeable - state.count }

    /// お手本の濃さと合うマスの割合
    var match: Double {
        var ok = 0
        for i in 0..<cloth.count where !cloth.isBound(i) && state.depth[i] == cloth.target[i] { ok += 1 }
        return Double(ok) / Double(cloth.dyeable)
    }

    var matchesPattern: Bool { match >= Cloth.matchGoal }

    /// 星：染めきる 1・お手本と 8 割合う +1・手数を 2 つ残す +1
    var stars: Int {
        guard finished, state.moves <= cloth.limit else { return 0 }
        var s = 1
        if matchesPattern { s += 1 }
        if cloth.limit - state.moves >= 2 { s += 1 }
        return s
    }

    /// となりの同じ色を広げる。新しく染まったマスを広がった順に返す
    private mutating func absorb() -> [Int] {
        var frontier = (0..<cloth.count).filter { state.stain[$0] }
        var new: [Int] = []
        while !frontier.isEmpty {
            var next: [Int] = []
            for i in frontier {
                for j in cloth.neighbors[i] where !state.stain[j] && state.color[j] == state.cur {
                    state.stain[j] = true
                    state.depth[j] = 1
                    state.count += 1
                    new.append(j)
                    next.append(j)
                }
            }
            frontier = next
        }
        return new
    }

    /// 壺 d を選ぶ（1 手）。同じ色なら染みが 1 段濃くなる
    @discardableResult
    mutating func dye(_ d: Int) -> [Int] {
        state.moves += 1
        if d == state.cur {
            for i in 0..<cloth.count where state.stain[i] {
                state.depth[i] = min(Cloth.maxDepth, state.depth[i] + 1)
            }
            return []
        }
        state.cur = d
        for i in 0..<cloth.count where state.stain[i] { state.color[i] = d }
        return absorb()
    }

    /// 媒染：染みの外の色を 1 つずつずらす（藍 → 茜 → 黄 …）。手数は使わない
    @discardableResult
    mutating func mordant() -> [Int] {
        state.mordantsUsed += 1
        for i in 0..<cloth.count where !state.stain[i] && state.color[i] >= 0 {
            state.color[i] = (state.color[i] + 1) % cloth.colors
        }
        return absorb()
    }

    @discardableResult
    mutating func apply(_ m: Move) -> [Int] {
        switch m {
        case .dye(let d): dye(d)
        case .mordant: mordant()
        }
    }

    /// その壺を選ぶと、新しく何マス染まるか（同じ色は 0）
    func gain(_ d: Int) -> Int {
        guard d != state.cur else { return 0 }
        var t = self
        return t.dye(d).count
    }

    /// 選べる手（いまの色以外の壺、媒染）
    func options() -> [Move] {
        var o: [Move] = (0..<cloth.colors).filter { $0 != state.cur }.map { .dye($0) }
        if canMordant { o.append(.mordant) }
        return o
    }
}

/// 解き手の手順の再生と、人のまね（テストと撮影で使う）
enum Players {
    static func play(_ cloth: Cloth, _ moves: [Move]) -> Dyeing {
        var d = Dyeing(cloth: cloth)
        for m in moves {
            if d.isOver { break }
            if m == .mordant && !d.canMordant { continue }
            d.apply(m)
        }
        return d
    }

    /// いま隣にいちばん多い色を選ぶだけの人（同じなら小さい番号）。濃くしない・媒染しない
    static func naive(_ cloth: Cloth) -> [Move] {
        var s = Dyeing(cloth: cloth)
        var out: [Move] = []
        while !s.isOver {
            var best = -1
            var pick = 0
            for d in 0..<cloth.colors where d != s.state.cur {
                var t = s
                t.dye(d)
                if t.state.count > best {
                    best = t.state.count
                    pick = d
                }
            }
            s.dye(pick)
            out.append(.dye(pick))
        }
        return out
    }

    /// 2 手先まで読む人（媒染も考える）。濃くしない
    static func reader(_ cloth: Cloth) -> [Move] {
        var s = Dyeing(cloth: cloth)
        var out: [Move] = []
        while !s.isOver {
            var bestKey: (Int, Int, Int)?
            var pick: Move = .dye(0)
            for a in s.options() {
                var t = s
                t.apply(a)
                let imm = t.state.count
                var two = imm
                if !t.isOver {
                    for b in t.options() {
                        var u = t
                        u.apply(b)
                        two = max(two, u.state.count)
                    }
                }
                let key = (two, imm, a == .mordant ? -1 : 0)
                if bestKey == nil || key > bestKey! {
                    bestKey = key
                    pick = a
                }
            }
            s.apply(pick)
            out.append(pick)
        }
        return out
    }
}
