import SwiftUI

/// 染め上がり・布が乾いた
struct ResultPanel: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    let model: DyeModel

    private var d: Dyeing { model.dyeing }

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.ink.opacity(0.22).ignoresSafeArea()
                .allowsHitTesting(false)
            VStack(alignment: .leading, spacing: Theme.gapM) {
                if d.finished {
                    HStack(alignment: .firstTextBaseline) {
                        Text("染め上がり").font(Theme.title(32)).foregroundStyle(Theme.indigoDeep)
                        Spacer()
                        stars
                    }
                    compare
                    HStack(spacing: Theme.gapM) {
                        stat("残りの手数", Text(verbatim: "\(d.movesLeft)"))
                        stat("お手本と合う", Text(verbatim: "\(Int((d.match * 100).rounded())) %"))
                        stat("染めたマス", Text(verbatim: "\(d.state.count)"))
                    }
                    hint
                } else {
                    Text("布が乾いた").font(Theme.title(30)).foregroundStyle(Theme.ink)
                    Text("あと \(d.remaining) マス。同じ布で、もう一度染められます（減点なし）。")
                        .font(Theme.label(14, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("こつ：いちばん多く広がる色だけでなく、次に広がる色も見ておく。")
                        .font(Theme.label(13, weight: .bold))
                        .foregroundStyle(Theme.madder)
                        .fixedSize(horizontal: false, vertical: true)
                }
                buttons
            }
            .padding(Theme.gapL)
            .frame(maxWidth: 520)
            .plank(Theme.cloth, radius: Theme.radiusL)
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
        .onAppear {
            if d.finished { app.offerProIfEarned(d) }
        }
    }

    /// お手本とあなたの布を並べる
    private var compare: some View {
        HStack(spacing: Theme.gapM) {
            VStack(spacing: 4) {
                ClothCanvas(cols: d.cloth.cols, rows: d.cloth.rows, looks: CellLook.target(d.cloth), detail: false)
                    .frame(height: 96)
                Text("お手本").font(Theme.label(11, weight: .heavy)).foregroundStyle(Theme.ink)
            }
            Image(systemName: "arrow.right")
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(Theme.madder)
            VStack(spacing: 4) {
                ClothCanvas(cols: d.cloth.cols, rows: d.cloth.rows, looks: CellLook.looks(d), fabric: app.fabric, detail: false)
                    .frame(height: 96)
                Text("あなたの布").font(Theme.label(11, weight: .heavy)).foregroundStyle(Theme.ink)
            }
            Spacer(minLength: 0)
        }
    }

    private var stars: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < d.stars ? "star.fill" : "star")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(i < d.stars ? Theme.gold : Theme.ink.opacity(0.35))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("星 \(d.stars)"))
    }

    @ViewBuilder
    private var hint: some View {
        if !d.matchesPattern {
            Text("お手本の濃い所まで広がったときに同じ壺をもう一度選ぶと、星が 1 つ増える。")
                .font(Theme.label(13, weight: .bold))
                .foregroundStyle(Theme.madder)
                .fixedSize(horizontal: false, vertical: true)
        } else if d.movesLeft < 2 {
            Text("手数を 2 つ残して染め上げると星 3。")
                .font(Theme.label(13, weight: .bold))
                .foregroundStyle(Theme.madder)
        }
    }

    private func stat(_ title: LocalizedStringKey, _ value: Text) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(Theme.label(11, weight: .bold)).foregroundStyle(Theme.inkSoft)
                .lineLimit(1).minimumScaleFactor(0.7)
            value.font(Theme.numeral(20)).monospacedDigit().foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            Button { model.restart() } label: {
                Text("もう一度")
                    .font(Theme.title(17))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .plank(Theme.woodTop)
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("main.retry")
            if d.finished {
                if let next = app.nextStage(after: d.cloth) {
                    Button {
                        dismiss()
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(350))
                            app.open(next)
                        }
                    } label: {
                        Text("次の布へ")
                            .font(Theme.title(17))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .indigoSlab()
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityIdentifier("main.next")
                } else {
                    ShareLink(item: shareText) {
                        Label("結果を共有", systemImage: "square.and.arrow.up")
                            .font(Theme.title(17))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .indigoSlab()
                    }
                    .accessibilityIdentifier("main.share")
                }
            } else {
                Button { dismiss() } label: {
                    Text("工房へもどる")
                        .font(Theme.title(17))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .indigoSlab()
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("main.home")
            }
        }
    }

    /// 共有の文：星と、布の小さな絵（濃さを 3 つの色の四角で）
    private var shareText: String {
        let s = String(repeating: "★", count: d.stars) + String(repeating: "☆", count: 3 - d.stars)
        let ja = (locale.language.languageCode?.identifier ?? "en") == "ja"
        let name = d.cloth.displayName(locale)
        var art = ""
        let step = max(1, d.cloth.cols / 6)
        for r in stride(from: 0, to: d.cloth.rows, by: step) {
            for c in stride(from: 0, to: d.cloth.cols, by: step) {
                let i = r * d.cloth.cols + c
                art += d.cloth.isBound(i) ? "⬜" : (d.state.depth[i] >= 3 ? "🟦" : (d.state.depth[i] == 2 ? "🔷" : "🔹"))
            }
            art += "\n"
        }
        let pct = "\(Int((d.match * 100).rounded()))%"
        return ja
            ? "あいぞめ広げ：\(name) \(s)・お手本と \(pct)\n\(art)"
            : "Indigo Spread: \(name) \(s) · \(pct) like the pattern\n\(art)"
    }
}
