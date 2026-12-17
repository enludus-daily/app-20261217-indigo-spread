import Foundation
import Observation
import SwiftUI

/// 1 枚を染める画面の状態。決まりは Dyeing が持つ
@MainActor
@Observable
final class DyeModel {
    let cloth: Cloth
    private(set) var dyeing: Dyeing
    private var history: [DyeState] = []
    /// この布で「もどす」を使ったか（1 枚に 1 回）
    private(set) var undoUsed = false
    /// 広がった順（マス → 何番目の波か）。広がる途中の絵に使う
    private(set) var wave: [Int: Int] = [:]
    private(set) var waveMax = 0
    /// 広がり始めた時刻（nil なら止まっている。止まっている間は描き直さない）
    private(set) var spreadStart: Date?
    /// 重ね染めの合図
    private(set) var deepenPulse = 0
    /// 媒染の合図
    private(set) var mordantPulse = 0
    /// 揺らす壺（選べない）
    var shakingPot: Int?
    /// 撮影・UI テスト：動き・音なし
    var calm = false
    /// 終わったことを記録したか
    var recorded = false

    static let spreadDuration = 0.65

    init(cloth: Cloth) {
        self.cloth = cloth
        dyeing = Dyeing(cloth: cloth)
    }

    var state: DyeState { dyeing.state }
    var canUndo: Bool { !history.isEmpty && !undoUsed && !dyeing.isOver }

    /// 壺を選ぶ（同じ色なら重ね染め）
    func choose(_ d: Int) {
        guard !dyeing.isOver, d >= 0, d < cloth.colors else { return }
        if d == state.cur && state.depth.allSatisfy({ $0 >= Cloth.maxDepth || $0 == 0 }) {
            // もう濃くならない
            shake(d)
            return
        }
        history.append(state)
        let deepen = d == state.cur
        let new = dyeing.dye(d)
        Feel.shared.play(.drip, volume: 0.5)
        if deepen {
            deepenPulse += 1
            Feel.shared.play(.deepen, volume: 0.55)
            Feel.shared.impact(.heavy, intensity: 0.8)
        } else if new.isEmpty {
            Feel.shared.impact(.soft, intensity: 0.5)
        } else {
            Feel.shared.play(.seep, volume: min(0.6, 0.38 + Float(new.count) * 0.012))
            Feel.shared.impact(new.count >= 10 ? .medium : .light, intensity: min(1, 0.5 + Double(new.count) * 0.03))
        }
        spread(new)
        afterMove()
    }

    /// 布のマスをタップ：そのマスの色の壺を選ぶ（染みの中は何もしない）
    func tapCell(_ i: Int) {
        guard !dyeing.isOver, i >= 0, i < cloth.count else { return }
        guard !state.stain[i], state.color[i] >= 0 else {
            Feel.shared.impact(.rigid, intensity: 0.3)
            return
        }
        choose(state.color[i])
    }

    func mordant() {
        guard dyeing.canMordant else {
            Feel.shared.play(.miss, volume: 0.45)
            Feel.shared.impact(.rigid, intensity: 0.4)
            return
        }
        history.append(state)
        let new = dyeing.mordant()
        mordantPulse += 1
        Feel.shared.play(.mordant, volume: 0.5)
        Feel.shared.notify(.warning)
        spread(new)
        afterMove()
    }

    /// 1 手もどす（1 枚に 1 回）
    func undo() {
        guard canUndo, let last = history.popLast() else { return }
        undoUsed = true
        dyeing = Dyeing(cloth: cloth, state: last)
        wave = [:]
        spreadStart = nil
        Feel.shared.play(.undo, volume: 0.35)
        Feel.shared.select()
    }

    /// 同じ布で最初から（減点なし）
    func restart() {
        history.removeAll()
        undoUsed = false
        recorded = false
        wave = [:]
        spreadStart = nil
        dyeing = Dyeing(cloth: cloth)
    }

    /// 撮影・デモ：手順を流す（動きなし）
    func replay(_ moves: [Move]) {
        for m in moves where !dyeing.isOver {
            if m == .mordant && !dyeing.canMordant { continue }
            history.append(state)
            dyeing.apply(m)
        }
    }

    /// 撮影：決まった局面から始める
    func load(_ d: Dyeing) {
        dyeing = d
    }

    /// いま広がる途中なら 0〜1
    func progress(at date: Date) -> Double {
        guard let start = spreadStart else { return 1 }
        return min(1, date.timeIntervalSince(start) / Self.spreadDuration)
    }

    private func shake(_ d: Int) {
        shakingPot = d
        Feel.shared.play(.miss, volume: 0.45)
        Feel.shared.impact(.rigid, intensity: 0.4)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(360))
            if shakingPot == d { shakingPot = nil }
        }
    }

    /// 新しく染まったマスに、広がった順の番号を付ける（となりの染みからの距離）
    private func spread(_ new: [Int]) {
        guard !calm, !new.isEmpty else {
            wave = [:]
            spreadStart = nil
            return
        }
        let set = Set(new)
        var rank: [Int: Int] = [:]
        var frontier = new.filter { i in cloth.neighbors[i].contains { j in state.stain[j] && !set.contains(j) } }
        if frontier.isEmpty { frontier = [new[0]] }
        for i in frontier { rank[i] = 0 }
        var r = 0
        while !frontier.isEmpty {
            r += 1
            var next: [Int] = []
            for i in frontier {
                for j in cloth.neighbors[i] where set.contains(j) && rank[j] == nil {
                    rank[j] = r
                    next.append(j)
                }
            }
            frontier = next
        }
        for i in new where rank[i] == nil { rank[i] = r }
        wave = rank
        waveMax = max(1, rank.values.max() ?? 1)
        let start = Date()
        spreadStart = start
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.spreadDuration + 0.05))
            if spreadStart == start { spreadStart = nil }
        }
    }

    private func afterMove() {
        if dyeing.finished {
            Feel.shared.play(.done, volume: 0.8)
            Feel.shared.notify(.success)
        } else if dyeing.isOver {
            Feel.shared.play(.dried, volume: 0.5)
            Feel.shared.notify(.error)
        }
    }
}
