import SwiftUI

@main
struct IndigoSpreadApp: App {
    @State private var app = AppModel()

    init() {
        // UI テスト（-uiTestFresh）では画面の切り替えの動きを止める（遅いシミュレータで「押せない」と誤って落ちないように）
        if ProcessInfo.processInfo.arguments.contains("-uiTestFresh") {
            UIView.setAnimationsEnabled(false)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(\.locale, app.options.japaneseScene ? Locale(identifier: "ja_JP") : Locale.current)
                .preferredColorScheme(.light)
                .tint(Theme.indigo)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        Group {
            if app.options.demo {
                DemoPlayer()
            } else if let scene = app.options.sceneName {
                ScreenshotScene(name: scene)
            } else {
                NavigationStack(path: $app.path) {
                    HomeView()
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: Route.self) { route in
                            switch route {
                            case .cloth(let id): DyeScreen(cloth: Catalog.stage(id)).id(id)
                            case .daily: DyeScreen(cloth: app.dailyStage)
                            }
                        }
                }
                .fullScreenCover(isPresented: $app.showOnboarding) {
                    OnboardingView()
                }
            }
        }
        .transaction { t in
            if app.options.calm { t.disablesAnimations = true }
        }
        .sheet(isPresented: $app.showPaywall) { PaywallView() }
        .sheet(isPresented: $app.showSettings) { SettingsView() }
        .task { await app.store.load() }
    }
}

/// 撮影とデモで使う布
enum ShotStage {
    /// 絞りと媒染と濃さ 3 段がある Pro の布
    static let play = 12
    /// 媒染を 2 回使う布
    static let mordant = 22
    /// デモ（無料の布）
    static let demo = 7
}

/// -demo：無料の布を人の操作なしで染める（YouTube の録画用。保存はしない）
struct DemoPlayer: View {
    @State private var model = DyeModel(cloth: Catalog.stage(ShotStage.demo))

    var body: some View {
        NavigationStack { DyeView(model: model).toolbar(.hidden, for: .navigationBar) }
            .task {
                try? await Task.sleep(for: .seconds(1.4))
                for move in model.cloth.solution {
                    switch move {
                    case .dye(let c): model.choose(c)
                    case .mordant: model.mordant()
                    }
                    try? await Task.sleep(for: .milliseconds(1_100))
                }
            }
    }
}

/// -screenshotScene <名前> で開く画面（CI の撮影）。名前の後ろの _ja は日本語で開く
struct ScreenshotScene: View {
    @Environment(AppModel.self) private var app
    let name: String
    @State private var model: DyeModel?
    @State private var ready = false

    var body: some View {
        Group {
            if ready { content } else { Theme.woodTop.ignoresSafeArea() }
        }
        .task { prepare() }
    }

    @ViewBuilder
    private var content: some View {
        switch name {
        case "onboarding": OnboardingView(startPage: 0)
        case "onboarding2": OnboardingView(startPage: 1)
        case "onboarding3": OnboardingView(startPage: 2)
        case "paywall": PaywallView()
        case "settings": SettingsView()
        case "demo": DemoPlayer()
        case "play", "first", "mordant", "result", "lost", "deep":
            if let model { NavigationStack { DyeView(model: model).toolbar(.hidden, for: .navigationBar) } }
        case "wide":
            if let model { WideFrame { NavigationStack { DyeView(model: model).toolbar(.hidden, for: .navigationBar) } } }
        case "widehome":
            WideFrame { NavigationStack { HomeView().toolbar(.hidden, for: .navigationBar) } }
        default:
            NavigationStack { HomeView().toolbar(.hidden, for: .navigationBar) }
        }
    }

    private func prepare() {
        app.progress = name == "empty" || name == "first" ? Progress(onboarded: true) : SampleProgress.make(today: app.today)
        let cloth = Catalog.stage(ShotStage.play)
        switch name {
        case "first":
            model = calm(DyeModel(cloth: Catalog.stage(1)))
        case "play", "wide":
            model = replayed(cloth, count: cloth.solution.count / 2)
        case "deep":
            // 重ね染めの直後
            let c = Catalog.stage(2)
            let idx = zip(c.solution, c.solution.dropFirst()).enumerated().first { $0.element.0 == $0.element.1 }?.offset ?? 2
            model = replayed(c, count: idx + 2)
        case "mordant":
            let c = Catalog.stage(ShotStage.mordant)
            let idx = c.solution.firstIndex(of: .mordant) ?? 1
            model = replayed(c, count: idx + 1)
        case "result":
            model = replayed(cloth, count: cloth.solution.count)
        case "lost":
            let lost = Catalog.stages.first { $0.naiveStars == 0 } ?? cloth
            let m = calm(DyeModel(cloth: lost))
            m.replay(Players.naive(lost))
            model = m
        default:
            break
        }
        ready = true
    }

    /// 解き手の手順を count 手まで流す
    private func replayed(_ cloth: Cloth, count: Int) -> DyeModel {
        let m = calm(DyeModel(cloth: cloth))
        m.replay(Array(cloth.solution.prefix(count)))
        return m
    }

    private func calm(_ m: DyeModel) -> DyeModel {
        m.calm = true
        return m
    }
}

/// 撮影用の見本の記録
enum SampleProgress {
    static func make(today: Int) -> Progress {
        var p = Progress(onboarded: true)
        let stars = [3, 3, 2, 3, 1, 3, 2, 3, 3, 2, 3, 2]
        for (i, s) in stars.enumerated() {
            let c = Catalog.stage(i + 1)
            // 星 1 の布は、濃くしない（お手本と合わない）染め方で干す
            let d = Players.play(c, s == 1 ? Players.naive(c) : c.solution)
            p.best[i + 1] = s
            p.dyed[i + 1] = DyedCloth(color: d.state.cur, depth: d.state.depth)
        }
        for back in [1, 2, 3, 5, 6] { p.dailyBest[today - back] = back == 1 ? 3 : 2 }
        p.cellsDyed = 2_740
        p.finishedCount = 19
        p.perfectCount = 8
        return p
    }
}

/// 広い画面（iPhone Duo の内側）の並びを、普通の画面に縮めて撮る
struct WideFrame<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            // 画面と同じ縦横の比で、幅 900 の広い画面として描いて縮める（下を空けない）
            let size = CGSize(width: 900, height: 900 * proxy.size.height / max(1, proxy.size.width))
            let scale = proxy.size.width / size.width
            content()
                .environment(\.horizontalSizeClass, .regular)
                .frame(width: size.width, height: size.height)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: proxy.size.width, height: size.height * scale, alignment: .topLeading)
                .frame(maxHeight: .infinity, alignment: .center)
        }
        .background(Theme.woodTop.ignoresSafeArea())
    }
}
