import Foundation
import Observation
import SwiftUI

/// 起動引数（UI テスト・撮影・デモ）
struct LaunchOptions: Sendable {
    let uiTestFresh: Bool
    let screenshotScene: String?
    let demo: Bool

    static var current: LaunchOptions {
        let args = ProcessInfo.processInfo.arguments
        let scene = UserDefaults.standard.string(forKey: "screenshotScene")
        return LaunchOptions(uiTestFresh: args.contains("-uiTestFresh"),
                             screenshotScene: (scene?.isEmpty ?? true) ? nil : scene,
                             demo: args.contains("-demo"))
    }

    /// 保存されたデータを読まず・書かない
    var isEphemeral: Bool { uiTestFresh || screenshotScene != nil || demo }
    /// 動きと音を止める
    var calm: Bool { uiTestFresh || screenshotScene != nil }
    /// 撮影の名前の _ja：日本語で開く（印の無い名前はシミュレータの言語＝英語で撮られる）
    var japaneseScene: Bool { screenshotScene?.hasSuffix("_ja") ?? false }
    var sceneName: String? {
        guard let s = screenshotScene else { return nil }
        return s.hasSuffix("_ja") ? String(s.dropLast(3)) : s
    }
}

enum Route: Hashable {
    case cloth(Int)
    case daily
}

@MainActor
@Observable
final class AppModel {
    static let progressKey = "indigospread.progress.v1"
    static let settingsKey = "indigospread.settings.v1"

    struct Settings: Codable, Equatable {
        var sound = true
        var haptics = true
        /// 壺の上に「+何マス」を見せる
        var showGain = true
    }

    let options: LaunchOptions
    var progress: Progress
    var settings: Settings { didSet { applySettings(); saveSettings() } }
    var path: [Route] = []
    var showOnboarding: Bool
    var showPaywall = false
    var showSettings = false
    let store: PurchaseStore
    /// 撮影で Pro の見た目を見せるときだけ true
    var previewPro = false

    var isPro: Bool { previewPro || store.entitlements.isPro }
    var fabric: Fabric { (progress.fabric.isPro && !isPro) ? .cotton : progress.fabric }

    static var bundleID: String { Bundle.main.bundleIdentifier ?? "com.enludus.daily.039" }
    static var proID: String { ProductID.pro(bundleID: bundleID) }

    init(options: LaunchOptions = .current) {
        self.options = options
        var loaded = Progress()
        var loadedSettings = Settings()
        if !options.isEphemeral {
            let defaults = UserDefaults.standard
            if let data = defaults.data(forKey: Self.progressKey), let p = try? JSONDecoder().decode(Progress.self, from: data) {
                loaded = p
            }
            if let data = defaults.data(forKey: Self.settingsKey), let s = try? JSONDecoder().decode(Settings.self, from: data) {
                loadedSettings = s
            }
        }
        progress = loaded
        settings = loadedSettings
        showOnboarding = !loaded.onboarded && !options.isEphemeral
        store = PurchaseStore(productIDs: [Self.proID], proProductIDs: [Self.proID])
        applySettings()
    }

    var today: Int { Catalog.dayNumber(for: Date()) }
    var dailyStage: Cloth { Catalog.daily(day: today) }
    var nextStage: Cloth { Catalog.stage(progress.nextStage(count: Catalog.stages.count)) }

    func canPlay(_ cloth: Cloth) -> Bool {
        if cloth.isDaily { return true }
        return progress.isUnlocked(cloth.id) && (!Catalog.isPro(cloth) || isPro)
    }

    func open(_ cloth: Cloth) {
        if cloth.isDaily {
            path.append(.daily)
            return
        }
        if Catalog.isPro(cloth) && !isPro {
            showPaywall = true
            return
        }
        guard canPlay(cloth) else { return }
        path.append(.cloth(cloth.id))
    }

    func finishOnboarding() {
        progress.onboarded = true
        showOnboarding = false
        save()
    }

    /// 「もどす」を使えるか：Pro か、お試しの 1 回が残っている
    var canUndoTrial: Bool { isPro || !progress.undoTrialUsed }

    func useUndoTrial() {
        guard !isPro else { return }
        progress.undoTrialUsed = true
        save()
    }

    /// 1 枚を終えた（1 枚ごとに保存）。いちばん良い結果なら true
    @discardableResult
    func finish(_ d: Dyeing) -> Bool {
        let result = d.finished ? DyedCloth(color: d.state.cur, depth: d.state.depth) : nil
        let best = progress.record(clothID: d.cloth.id, isDaily: d.cloth.isDaily, stars: d.stars,
                                   cells: d.state.count, perfect: d.finished && d.match >= 1, result: result, day: today)
        save()
        return best
    }

    /// 無料の最後の 10 枚目を染めた日・今日の布で星 3 の日に、1 度だけ Pro を見せる
    func offerProIfEarned(_ d: Dyeing) {
        guard !isPro, progress.paywallShownDay != today, !options.isEphemeral else { return }
        let earned = (d.cloth.id == Catalog.freeCount && !d.cloth.isDaily && d.stars > 0)
            || (d.cloth.isDaily && d.stars == 3)
        guard earned else { return }
        progress.paywallShownDay = today
        save()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            showPaywall = true
        }
    }

    /// 結果の「次の布へ」：いまの布の画面を、次の布に入れかえる（戻って開き直さない。UI テストでは動きなし）
    func openNext(_ cloth: Cloth) {
        guard canPlay(cloth) || Catalog.isPro(cloth) else { return }
        if Catalog.isPro(cloth) && !isPro {
            showPaywall = true
            return
        }
        var t = Transaction()
        t.disablesAnimations = options.calm
        withTransaction(t) {
            if path.isEmpty {
                path.append(.cloth(cloth.id))
            } else {
                path[path.count - 1] = .cloth(cloth.id)
            }
        }
    }

    func nextStage(after cloth: Cloth) -> Cloth? {
        guard !cloth.isDaily, cloth.id < Catalog.stages.count else { return nil }
        return Catalog.stage(cloth.id + 1)
    }

    func setFabric(_ f: Fabric) {
        if f.isPro && !isPro {
            showSettings = false
            showPaywall = true
            return
        }
        progress.fabric = f
        save()
    }

    func save() {
        guard !options.isEphemeral, let data = try? JSONEncoder().encode(progress) else { return }
        UserDefaults.standard.set(data, forKey: Self.progressKey)
    }

    private func saveSettings() {
        guard !options.isEphemeral, let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: Self.settingsKey)
    }

    private func applySettings() {
        let feel = Feel.shared
        feel.allowed = !options.calm
        feel.soundOn = settings.sound
        feel.hapticsOn = settings.haptics
    }
}
