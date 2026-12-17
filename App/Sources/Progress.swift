import Foundation

/// 布の種類（綿は無料。麻・絹は Pro）。布目の描き方が変わる
enum Fabric: String, CaseIterable, Codable, Sendable {
    case cotton, linen, silk
    var isPro: Bool { self != .cotton }
}

/// 染め上がった布の写し（物干しに並べる絵）
struct DyedCloth: Codable, Equatable, Sendable {
    /// 最後の色
    var color: Int
    /// マスごとの濃さを "0"〜"3" で（0 は絞り）
    var depths: String

    init(color: Int, depth: [Int]) {
        self.color = color
        depths = String(depth.map { Character(String(max(0, min(3, $0)))) })
    }

    var depthList: [Int] { depths.map { $0.wholeNumberValue ?? 0 } }
}

/// 記録（端末の中だけ。UserDefaults に JSON で保存する。1 枚ごとに保存し、毎秒は保存しない）
struct Progress: Codable, Equatable, Sendable {
    var onboarded = false
    /// 布の番号 → いちばん多い星
    var best: [Int: Int] = [:]
    /// 布の番号 → いちばん良かったときの染め上がり
    var dyed: [Int: DyedCloth] = [:]
    /// 日の番号 → 今日の布の星
    var dailyBest: [Int: Int] = [:]
    /// 染めたマスの合計（染めきれなくても、染めた分は数える）
    var cellsDyed = 0
    /// 染め上げた回数
    var finishedCount = 0
    /// お手本どおり（全マス合う）に染めた回数
    var perfectCount = 0
    var fabric: Fabric = .cotton
    /// 「もどす」のお試し（Pro でない人に 1 回）
    var undoTrialUsed = false
    /// 課金の画面を自動で出した日（同じ日に 2 度は出さない）
    var paywallShownDay: Int?

    var totalStars: Int { best.values.reduce(0, +) }

    func isUnlocked(_ id: Int) -> Bool { id <= 1 || (best[id - 1] ?? 0) >= 1 }

    /// 次に染める布（まだ染め上げていない最初の布）
    func nextStage(count: Int) -> Int {
        for id in 1...count where (best[id] ?? 0) == 0 { return id }
        return count
    }

    /// 今日の布を続けて染めた日数（今日か昨日まで続いていれば数える）
    func streak(today: Int) -> Int {
        var day = (dailyBest[today] ?? 0) > 0 ? today : today - 1
        var n = 0
        while (dailyBest[day] ?? 0) > 0 {
            n += 1
            day -= 1
        }
        return n
    }

    /// 1 反＝ 1,000 マスとして、染めた反物の長さ
    var bolts: Double { Double(cellsDyed) / 1_000 }

    /// 1 枚を終えた。いちばん良い星なら true
    @discardableResult
    mutating func record(clothID: Int, isDaily: Bool, stars: Int, cells: Int, perfect: Bool, result: DyedCloth?, day: Int) -> Bool {
        cellsDyed += cells
        guard stars > 0 else { return false }
        finishedCount += 1
        if perfect { perfectCount += 1 }
        if isDaily {
            let old = dailyBest[day] ?? 0
            dailyBest[day] = max(old, stars)
            return stars > old
        }
        let old = best[clothID] ?? 0
        if stars >= old, let result { dyed[clothID] = result }
        best[clothID] = max(old, stars)
        return stars > old
    }
}
