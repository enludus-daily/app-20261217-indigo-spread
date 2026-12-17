import Foundation
import Testing
@testable import IndigoSpread

/// 決まりの振る舞い（小さな布で確かめる）
struct RulesTests {
    /// 3×2 の布：
    /// 0 0 1
    /// 2 x 1
    static func small(limit: Int = 5, mordants: Int = 1, colors: Int = 3, grid: String = "001" + "2x1") -> Cloth {
        Cloth(id: 99, name: "t", nameEN: "t",
              seed: Seed(cols: 3, rows: 2, colors: colors, limit: limit, mordants: mordants, grid: grid, solution: "1", naiveStars: 0, readerStars: 0))
    }

    @Test func startSpreadsOverTheSameColor() {
        let d = Dyeing(cloth: Self.small())
        #expect(d.state.count == 2)
        #expect(d.state.stain[0] && d.state.stain[1])
        #expect(!d.state.stain[2])
    }

    @Test func choosingAColorSpreadsToNeighbours() {
        var d = Dyeing(cloth: Self.small())
        let new = d.dye(1)
        #expect(Set(new) == [2, 5])
        #expect(d.state.moves == 1)
        #expect(d.state.cur == 1)
        #expect(d.state.count == 4)
    }

    @Test func boundCellsAreNeverDyedAndNotCounted() {
        let c = Self.small()
        #expect(c.dyeable == 5)
        var d = Dyeing(cloth: c)
        d.dye(1)
        d.dye(2)
        #expect(d.finished)
        #expect(!d.state.stain[4])
        #expect(d.state.depth[4] == 0)
    }

    @Test func sameColorDeepensUpToThreeSteps() {
        var d = Dyeing(cloth: Self.small(limit: 9))
        d.dye(0)
        #expect(d.state.depth[0] == 2)
        d.dye(0)
        #expect(d.state.depth[0] == 3)
        d.dye(0)
        #expect(d.state.depth[0] == Cloth.maxDepth)
        #expect(d.state.moves == 3)
        // あとから染まったマスは 1 段から
        d.dye(1)
        #expect(d.state.depth[2] == 1)
        #expect(d.state.depth[1] == 3)
    }

    @Test func mordantShiftsTheRestAndCostsNoMove() {
        var d = Dyeing(cloth: Self.small())
        // 染みの外：1→2、2→0（3 色で回る）。染みは 0 なので、左下（2→0）がしみ込む
        let new = d.mordant()
        #expect(d.state.moves == 0)
        #expect(d.state.color[2] == 2)
        #expect(new == [3])
        #expect(d.mordantsLeft == 0)
        #expect(!d.canMordant)
    }

    @Test func runningOutOfMovesDriesTheCloth() {
        var d = Dyeing(cloth: Self.small(limit: 1))
        d.dye(2)
        #expect(d.isOver)
        #expect(d.dried)
        #expect(d.stars == 0)
    }

    @Test func starsCountFinishingPatternAndSpareMoves() {
        // お手本＝解き手の手順 "1"→ そのあと "2" で染めきる前提の布
        let c = Cloth(id: 98, name: "t", nameEN: "t",
                      seed: Seed(cols: 3, rows: 2, colors: 3, limit: 4, mordants: 0, grid: "0012x1", solution: "12", naiveStars: 0, readerStars: 0))
        let d = Players.play(c, c.solution)
        #expect(d.finished)
        #expect(d.match == 1)
        #expect(d.stars == 3)
        // 手数を 1 つしか残さないと星 2
        let tight = Players.play(c, [.dye(0), .dye(1), .dye(2)])
        #expect(tight.movesLeft == 1)
        #expect(!tight.matchesPattern || tight.stars == 2)
        #expect(tight.stars <= 2)
    }

    @Test func gainPreviewsNewCellsWithoutChangingState() {
        let d = Dyeing(cloth: Self.small())
        #expect(d.gain(1) == 2)
        #expect(d.gain(0) == 0)
        #expect(d.state.moves == 0)
    }
}

/// 30 枚と日替わり 60 枚（scripts/sim/build.py が作り、Python の解き手と人のまねで確かめた値と突き合わせる）
struct CatalogTests {
    @Test func thereAreThirtyClothsAndSixtyDailies() {
        #expect(Catalog.stages.count == 30)
        #expect(StageData.daily.count == 60)
        #expect(Catalog.names.count == 30)
    }

    @Test func everyClothHasAThreeStarSolution() {
        for c in Catalog.stages + (0..<60).map({ Catalog.daily(day: $0) }) {
            let d = Players.play(c, c.solution)
            #expect(d.finished, "布 \(c.id) が染めきれない")
            #expect(d.match == 1, "布 \(c.id) がお手本と合わない")
            #expect(d.stars == 3, "布 \(c.id) が星 3 にならない")
            #expect(c.limit - d.state.moves >= 2)
        }
    }

    @Test func naivePlayerMatchesPython() {
        for c in Catalog.stages + (0..<60).map({ Catalog.daily(day: $0) }) {
            let d = Players.play(c, Players.naive(c))
            #expect(d.stars == c.naiveStars, "布 \(c.id)：まねの人の星が Python と違う")
        }
    }

    @Test func readerPlayerMatchesPython() {
        for c in Catalog.stages + (0..<60).map({ Catalog.daily(day: $0) }) {
            let d = Players.play(c, Players.reader(c))
            #expect(d.stars == c.readerStars, "布 \(c.id)：読む人の星が Python と違う")
        }
    }

    /// 怖さ：いちばん多い色を選ぶだけの人は 3〜5 割が手数を超える。2 手先と媒染を読む人は 1 割前後
    @Test func tensionIsInTheRightRange() {
        let naiveFail = Catalog.stages.filter { Players.play($0, Players.naive($0)).stars == 0 }.count
        let readerFail = Catalog.stages.filter { Players.play($0, Players.reader($0)).stars == 0 }.count
        #expect((9...15).contains(naiveFail), "まねの人 \(naiveFail)/30")
        #expect(readerFail <= 4, "読む人 \(readerFail)/30")
        let dailies = (0..<60).map { Catalog.daily(day: $0) }
        let dn = dailies.filter { Players.play($0, Players.naive($0)).stars == 0 }.count
        let dr = dailies.filter { Players.play($0, Players.reader($0)).stars == 0 }.count
        #expect((18...30).contains(dn), "日替わり まねの人 \(dn)/60")
        #expect(dr <= 9, "日替わり 読む人 \(dr)/60")
    }

    /// うれしさ：お手本の濃い所を読まずに（濃くせずに）染めると、星 2 の「お手本 8 割」に届かない布がほとんど
    @Test func deepeningMattersForThePattern() {
        let deep = Catalog.stages.filter(\.hasDeep)
        #expect(deep.count >= 28)
        let missed = deep.filter { !Players.play($0, Players.naive($0)).matchesPattern }.count
        #expect(missed * 10 >= deep.count * 8, "濃くしなくても合う布が多すぎる：\(deep.count - missed)")
    }

    /// 最初の 1 枚：絞り・媒染・濃い所なし。何も考えずに（いちばん多い色を選ぶだけで）も染め上がる
    @Test func firstClothIsGentle() {
        let c = Catalog.stage(1)
        #expect(!c.hasBound)
        #expect(c.mordants == 0)
        #expect(!c.hasDeep)
        #expect(Players.play(c, Players.naive(c)).stars >= 2)
        #expect(Players.play(Catalog.stage(2), Players.naive(Catalog.stage(2))).stars >= 1)
    }

    @Test func difficultyGrows() {
        #expect(Catalog.stage(30).count > Catalog.stage(1).count)
        #expect(Catalog.stage(30).colors == 5)
        #expect(Catalog.stage(30).mordants == 2)
        #expect(Catalog.stages.filter { $0.mordants > 0 }.allSatisfy { $0.solution.contains(.mordant) })
    }

    @Test func dailyIsTheSameAllDay() {
        let a = Catalog.daily(day: 350)
        let b = Catalog.daily(day: 350)
        #expect(a.cells == b.cells)
        #expect(a.isDaily)
        #expect(Catalog.daily(day: -1).cells == Catalog.daily(day: 59).cells)
    }

    @Test func proStartsAtEleven() {
        #expect(!Catalog.isPro(Catalog.stage(10)))
        #expect(Catalog.isPro(Catalog.stage(11)))
        #expect(!Catalog.isPro(Catalog.daily(day: 3)))
    }
}

struct ProgressTests {
    @Test func unlockingFollowsFinishedCloths() {
        var p = Progress()
        #expect(p.isUnlocked(1))
        #expect(!p.isUnlocked(2))
        p.record(clothID: 1, isDaily: false, stars: 2, cells: 80, perfect: false, result: DyedCloth(color: 0, depth: [1, 2]), day: 10)
        #expect(p.isUnlocked(2))
        #expect(p.nextStage(count: 30) == 2)
        #expect(p.dyed[1]?.depthList == [1, 2])
        #expect(p.cellsDyed == 80)
    }

    @Test func driedClothCountsCellsButNoStars() {
        var p = Progress()
        let best = p.record(clothID: 1, isDaily: false, stars: 0, cells: 40, perfect: false, result: nil, day: 10)
        #expect(!best)
        #expect(p.best[1] == nil)
        #expect(p.cellsDyed == 40)
        #expect(p.finishedCount == 0)
    }

    @Test func bestStarsAreKept() {
        var p = Progress()
        p.record(clothID: 3, isDaily: false, stars: 3, cells: 1, perfect: true, result: DyedCloth(color: 1, depth: [3]), day: 1)
        p.record(clothID: 3, isDaily: false, stars: 1, cells: 1, perfect: false, result: DyedCloth(color: 2, depth: [1]), day: 2)
        #expect(p.best[3] == 3)
        #expect(p.dyed[3]?.color == 1)
        #expect(p.perfectCount == 1)
    }

    @Test func streakCountsDailyCloths() {
        var p = Progress()
        for day in [7, 8, 9] { p.record(clothID: 1000, isDaily: true, stars: 1, cells: 1, perfect: false, result: nil, day: day) }
        #expect(p.streak(today: 9) == 3)
        #expect(p.streak(today: 10) == 3)
        #expect(p.streak(today: 11) == 0)
    }

    @Test func progressSurvivesEncoding() throws {
        var p = Progress(onboarded: true)
        p.record(clothID: 2, isDaily: false, stars: 3, cells: 99, perfect: true, result: DyedCloth(color: 0, depth: [0, 1, 2, 3]), day: 4)
        p.fabric = .silk
        let back = try JSONDecoder().decode(Progress.self, from: JSONEncoder().encode(p))
        #expect(back == p)
    }
}
