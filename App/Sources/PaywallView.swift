import StoreKit
import SwiftUI

/// Pro（買い切り）。価値を感じた直後（無料の 10 枚目を染めた日・今日の布で星 3 の日）と、
/// 鍵の布・もどす（お試し 1 回のあと）・鍵の布の種類・設定から開く
struct PaywallView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false
    @State private var message: LocalizedStringKey?

    var body: some View {
        ZStack {
            WorkshopBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.gapL) {
                    HStack {
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.ink)
                                .frame(width: 38, height: 38).plank(radius: 19)
                        }
                        .accessibilityLabel(Text("閉じる"))
                        .accessibilityIdentifier("paywall.close")
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("もっと深い藍へ").font(Theme.title(34)).foregroundStyle(Theme.indigoDeep)
                        Text("あいぞめ広げ Pro").font(Theme.label(15, weight: .heavy)).foregroundStyle(Theme.madder)
                    }
                    feature("square.grid.3x3.fill", "あと 20 枚の布（11〜30）", "大きな布、5 色の壺、2 回の媒染、濃さ 3 段のお手本。どの布も、解き手で星 3 の手順があると確かめてある。")
                    feature("arrow.uturn.backward", "もどす（1 枚に 1 回）", "選びまちがえた壺・早すぎた重ね染めを 1 手もどせる。")
                    feature("square.stack.3d.up.fill", "布の種類 2 つ", "綿のほかに、太い糸の麻と、光る絹。物干しの布も変わる。")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("今日の布と 1〜10 の布は、ずっと無料。").font(Theme.label(14, weight: .bold)).foregroundStyle(Theme.ink)
                        Text("買い切り。月ごとの支払いはありません。家族で共有できます。")
                            .font(Theme.label(13, weight: .medium)).foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let message {
                        Text(message).font(Theme.label(14, weight: .bold)).foregroundStyle(Theme.madder)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Button { app.isPro ? dismiss() : buy() } label: {
                        Label(app.isPro ? "Pro を使っています" : buyTitle, systemImage: app.isPro ? "checkmark" : "drop.fill")
                            .font(Theme.title(20)).foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .indigoSlab()
                    }
                    .buttonStyle(PressStyle())
                    .disabled(busy)
                    .accessibilityIdentifier("main.buy")
                    Button("購入を復元") { restore() }
                        .font(Theme.label(14, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .accessibilityIdentifier("paywall.restore")
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
        }
        .task { if app.store.loadState == .idle { await app.store.load() } }
    }

    private var product: Product? { app.store.products.first }

    private var buyTitle: LocalizedStringKey {
        if let product { return "\(product.displayPrice) で買う（1 回だけ）" }
        return "¥480 で買う（1 回だけ）"
    }

    private func feature(_ icon: String, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.indigo))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.title(18)).foregroundStyle(Theme.ink)
                Text(detail).font(Theme.label(14, weight: .regular)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .plank(Theme.cloth)
    }

    private func buy() {
        guard let product else {
            message = "いまは App Store につながりません。少しあとでもう一度。"
            return
        }
        busy = true
        Task {
            let outcome = await app.store.purchase(product)
            busy = false
            switch outcome {
            case .purchased:
                Feel.shared.play(.done, volume: 0.8)
                Feel.shared.notify(.success)
                dismiss()
            case .pending: message = "承認を待っています。"
            case .cancelled: break
            case .failed: message = "買えませんでした。もう一度お試しください。"
            }
        }
    }

    private func restore() {
        Task {
            await app.store.restore()
            message = app.isPro ? "Pro をもどしました。" : "もどせる購入は見つかりませんでした。"
        }
    }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            ZStack {
                WorkshopBackdrop()
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.gapL) {
                        section("音と振動") {
                            Toggle("効果音", isOn: $app.settings.sound)
                            Toggle("振動", isOn: $app.settings.haptics)
                        }
                        section("見え方") {
                            Toggle("壺の上に、広がるマスの数を見せる", isOn: $app.settings.showGain)
                            Text("消すと、布を見て数えながら染めます（上級者向け）。")
                                .font(Theme.label(12, weight: .medium)).foregroundStyle(Theme.ink)
                        }
                        section("布の種類") {
                            HStack(spacing: Theme.gapM) {
                                ForEach(Fabric.allCases, id: \.self) { f in
                                    Button { app.setFabric(f) } label: {
                                        VStack(spacing: 4) {
                                            ClothCanvas(cols: 4, rows: 3, looks: Array(repeating: CellLook.dyed(0, 2, 1), count: 12), fabric: f)
                                                .frame(width: 64)
                                                .overlay(Rectangle().stroke(Theme.madder, lineWidth: app.fabric == f ? 3 : 0))
                                                .overlay {
                                                    if f.isPro && !app.isPro {
                                                        Image(systemName: "lock.fill").font(.system(size: 13)).foregroundStyle(.white)
                                                    }
                                                }
                                            Text(fabricName(f)).font(Theme.label(12, weight: .bold))
                                        }
                                    }
                                    .accessibilityLabel(Text(fabricName(f)))
                                }
                            }
                        }
                        section("Pro") {
                            Button(app.isPro ? LocalizedStringKey("Pro を使っています") : LocalizedStringKey("Pro について")) { app.showSettings = false; app.showPaywall = true }
                            Button("購入を復元") { Task { await app.store.restore() } }
                        }
                        section("ほか") {
                            Button("はじめの案内をもう一度") {
                                app.showSettings = false
                                app.showOnboarding = true
                            }
                            Text("記録は、この iPhone の中だけに保存します。外へ送りません。")
                                .font(Theme.label(12, weight: .medium)).foregroundStyle(Theme.ink)
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle(Text("設定"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
        .tint(Theme.indigo)
    }

    private func fabricName(_ f: Fabric) -> LocalizedStringKey {
        switch f {
        case .cotton: "綿"
        case .linen: "麻"
        case .silk: "絹"
        }
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Theme.gapM) {
            Text(title).font(Theme.title(18)).foregroundStyle(Theme.ink)
            content()
                .font(Theme.label(15, weight: .medium))
                .foregroundStyle(Theme.ink)
        }
        .padding(Theme.gapM)
        .frame(maxWidth: .infinity, alignment: .leading)
        .plank(Theme.cloth)
    }
}
