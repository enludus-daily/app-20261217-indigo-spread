import SwiftUI

/// はじめの案内（3 枚）。絵は本物の布と壺の部品で見せる
struct OnboardingView: View {
    @Environment(AppModel.self) private var app
    @State private var page: Int

    init(startPage: Int = 0) {
        _page = State(initialValue: startPage)
    }

    var body: some View {
        ZStack {
            WorkshopBackdrop()
            VStack(spacing: Theme.gapL) {
                HStack {
                    Spacer()
                    Button("とばす") { app.finishOnboarding() }
                        .font(Theme.label(15, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityIdentifier("onboarding.skip")
                }
                .padding(.horizontal, 20)
                // ページ送りは自前（TabView(.page) は撮影で黒い丸が出た。2026-11-09）
                pageView(page)
                    .id(page)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                    .frame(maxHeight: .infinity)
                    .gesture(DragGesture(minimumDistance: 30).onEnded { v in
                        if v.translation.width < -40, page < 2 { withAnimation { page += 1 } }
                        if v.translation.width > 40, page > 0 { withAnimation { page -= 1 } }
                    })
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule().fill(i == page ? Theme.indigo : Theme.ink.opacity(0.25))
                            .frame(width: i == page ? 22 : 8, height: 8)
                    }
                }
                Button {
                    if page < 2 {
                        withAnimation { page += 1 }
                    } else {
                        app.finishOnboarding()
                    }
                } label: {
                    Text(page < 2 ? LocalizedStringKey("つぎへ") : LocalizedStringKey("最初の布へ"))
                        .font(Theme.title(20))
                        .foregroundStyle(.white)
                        .frame(maxWidth: 480, minHeight: 56)
                        .frame(maxWidth: .infinity)
                        .indigoSlab(radius: Theme.radiusL)
                }
                .buttonStyle(PressStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
                .accessibilityIdentifier("main.onboarding.next")
            }
        }
    }

    @ViewBuilder
    private func pageView(_ i: Int) -> some View {
        VStack(spacing: Theme.gapL) {
            Spacer(minLength: 0)
            Group {
                switch i {
                case 0: spreadPicture
                case 1: deepenPicture
                default: shiboriPicture
                }
            }
            .frame(maxWidth: 440)
            .frame(height: 240)
            VStack(spacing: 10) {
                Text(title(i))
                    .font(Theme.title(30))
                    .foregroundStyle(Theme.indigoDeep)
                    .multilineTextAlignment(.center)
                Text(detail(i))
                    .font(Theme.label(16, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)
            Spacer(minLength: 0)
        }
    }

    private func title(_ i: Int) -> LocalizedStringKey {
        switch i {
        case 0: "壺を選ぶと、染みが広がる"
        case 1: "同じ壺で、もう一段濃く"
        default: "絞りと媒染を読む"
        }
    }

    private func detail(_ i: Int) -> LocalizedStringKey {
        switch i {
        case 0: "左上の染みが選んだ色に変わり、となりの同じ色のマスへしみ込む。決まった手数で布を全部染めれば染め上がり。"
        case 1: "同じ色を続けて選ぶと、いまの染みが 1 段濃くなる（3 段まで）。染め上がると、その濃さのとおり藍に仕上がる。お手本と 8 割合えば星がもう 1 つ。"
        default: "糸で縛った所は白く残り、回り道になる。媒染は手数を使わず、まだの所の色を 1 つずつずらす。"
        }
    }

    /// 染めかけの布（第 1 枚を 3 手染めたところ）
    private var spreadPicture: some View {
        let c = Catalog.stage(1)
        let d = Players.play(c, Array(c.solution.prefix(3)))
        return HStack(spacing: 18) {
            ClothCanvas(cols: c.cols, rows: c.rows, looks: CellLook.looks(Dyeing(cloth: c)))
                .frame(width: 130)
            Image(systemName: "arrow.right")
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(Theme.madder)
            ClothCanvas(cols: c.cols, rows: c.rows, looks: CellLook.looks(d))
                .frame(width: 130)
        }
    }

    /// 濃さの 3 段
    private var deepenPicture: some View {
        HStack(alignment: .bottom, spacing: 16) {
            ForEach(1...3, id: \.self) { depth in
                VStack(spacing: 8) {
                    ClothCanvas(cols: 4, rows: 5, looks: Array(repeating: CellLook.dyed(0, depth, 1), count: 20))
                        .frame(width: 80)
                    Text(verbatim: String(repeating: "●", count: depth))
                        .font(Theme.label(12, weight: .heavy))
                        .foregroundStyle(Theme.indigo)
                }
            }
            DyePot(color: 0, depth: 3, current: true)
                .frame(width: 70, height: 66)
        }
    }

    /// 絞りの糸と媒染の甕
    private var shiboriPicture: some View {
        let looks: [CellLook] = (0..<30).map { (i: Int) -> CellLook in
            [8, 9, 14, 20, 21].contains(i) ? CellLook.bound : (i % 6 < 3 ? CellLook.dyed(0, 2, 1) : CellLook.pale((i / 2) % 4))
        }
        return HStack(spacing: 22) {
            ClothCanvas(cols: 6, rows: 5, looks: looks)
                .frame(width: 180)
            VStack(spacing: 6) {
                MordantPot().frame(width: 70, height: 66)
                HStack(spacing: 2) {
                    ForEach(0..<4, id: \.self) { k in
                        Circle().fill(Theme.dye(k, depth: 2)).frame(width: 12, height: 12)
                        if k < 3 {
                            Image(systemName: "chevron.right").font(.system(size: 8, weight: .heavy)).foregroundStyle(Theme.ink)
                        }
                    }
                }
            }
        }
    }
}
