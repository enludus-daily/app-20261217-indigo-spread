import SwiftUI

/// ホーム（工房）：今日の布・染めた反物の長さ・30 枚の物干し
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var hSize
    @Environment(\.locale) private var locale

    private var wide: Bool { hSize == .regular }

    var body: some View {
        ZStack {
            WorkshopBackdrop()
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.gapL) {
                        top
                        if wide {
                            HStack(alignment: .top, spacing: Theme.gapL) {
                                VStack(spacing: Theme.gapL) {
                                    today
                                    totals
                                }
                                .frame(maxWidth: .infinity)
                                line.frame(maxWidth: .infinity)
                            }
                        } else {
                            today
                            totals
                            line
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
                .scrollIndicators(.hidden)
                playBar
            }
        }
    }

    private var top: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 0) {
                Text("藍染めの工房")
                    .font(Theme.label(13, weight: .heavy))
                    .foregroundStyle(Theme.madder)
                Text("あいぞめ広げ")
                    .font(Theme.title(34))
                    .foregroundStyle(Theme.indigoDeep)
            }
            Spacer()
            Button { app.showSettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .plank(radius: 22)
            }
            .accessibilityLabel(Text("設定"))
            .accessibilityIdentifier("home.settings")
        }
        .padding(.top, 6)
    }

    /// 今日の布（日替わり。同じ日は同じ布）
    private var today: some View {
        let cloth = app.dailyStage
        let stars = app.progress.dailyBest[app.today] ?? 0
        let streak = app.progress.streak(today: app.today)
        return Button { app.open(cloth) } label: {
            HStack(alignment: .top, spacing: Theme.gapM) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("今日の布")
                        .font(Theme.label(13, weight: .heavy))
                        .foregroundStyle(Theme.madder)
                    Text("お手本どおりに染める")
                        .font(Theme.title(22))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        info("\(cloth.limit) 手")
                        if cloth.hasBound { info("絞り") }
                        if cloth.mordants > 0 { info("媒染 \(cloth.mordants)") }
                    }
                    HStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: i < stars ? "star.fill" : "star")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(i < stars ? Theme.gold : Theme.ink.opacity(0.4))
                        }
                    }
                    Label {
                        Text(streak > 0 ? LocalizedStringKey("連続 \(streak) 日") : LocalizedStringKey("今日から連続をはじめよう"))
                            .monospacedDigit()
                    } icon: {
                        Image(systemName: "drop.fill").foregroundStyle(Theme.indigo)
                    }
                    .font(Theme.label(13, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                }
                Spacer(minLength: 0)
                VStack(spacing: 6) {
                    ClothCanvas(cols: cloth.cols, rows: cloth.rows, looks: CellLook.target(cloth), detail: false)
                        .frame(width: 104)
                    Text(stars > 0 ? LocalizedStringKey("染めた・もう一度") : LocalizedStringKey("染める"))
                        .font(Theme.title(15))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .indigoSlab(radius: 15)
                }
            }
            .padding(Theme.gapL)
            .frame(maxWidth: .infinity, alignment: .leading)
            .plank(Theme.cloth, radius: Theme.radiusL)
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("main.daily")
    }

    private func info(_ s: LocalizedStringKey) -> some View {
        Text(s)
            .font(Theme.label(11, weight: .bold))
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(Theme.woodBottom).allowsHitTesting(false))
    }

    /// 染めた反物の長さ（積み上げ）
    private var totals: some View {
        let p = app.progress
        return VStack(alignment: .leading, spacing: Theme.gapS) {
            Text("これまでに染めた反物")
                .font(Theme.label(13, weight: .heavy))
                .foregroundStyle(Theme.ink)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: p.bolts.formatted(.number.precision(.fractionLength(1))))
                    .font(Theme.numeral(32))
                    .monospacedDigit()
                    .foregroundStyle(Theme.indigoDeep)
                Text("反")
                    .font(Theme.title(18))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text("\(p.cellsDyed) マス")
                    .font(Theme.label(13, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.madder)
            }
            // 1 反の目盛り（藍の濃さが 3 段で進む）
            GeometryReader { g in
                let f = p.bolts.truncatingRemainder(dividingBy: 1)
                ZStack(alignment: .leading) {
                    Rectangle().fill(Theme.weave)
                    Rectangle().fill(LinearGradient(colors: [Theme.dye(0, depth: 1), Theme.dye(0, depth: 2), Theme.dye(0, depth: 3)],
                                                    startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(6, g.size.width * f))
                }
            }
            .frame(height: 10)
            HStack(spacing: Theme.gapM) {
                stat("染め上げ", "\(p.finishedCount)")
                stat("星", "\(p.totalStars)/90")
                stat("お手本どおり", "\(p.perfectCount)")
            }
        }
        .padding(Theme.gapL)
        .plank(Theme.cloth, radius: Theme.radiusL)
    }

    private func stat(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(Theme.label(11, weight: .bold)).foregroundStyle(Theme.inkSoft)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(verbatim: value).font(Theme.numeral(19)).monospacedDigit().foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 30 枚の物干し（染め上げた布は、その染まり方で干される）
    private var line: some View {
        VStack(alignment: .leading, spacing: Theme.gapM) {
            HStack {
                Text("物干し 30 枚").font(Theme.title(22)).foregroundStyle(Theme.ink)
                Spacer()
                if !app.isPro {
                    Button { app.showPaywall = true } label: {
                        Label("11〜30 は Pro", systemImage: "lock.fill")
                            .font(Theme.label(12, weight: .heavy))
                            .foregroundStyle(Theme.madder)
                    }
                    .accessibilityIdentifier("home.pro")
                }
            }
            ForEach(0..<6, id: \.self) { row in
                VStack(spacing: 0) {
                    HangingPole()
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(0..<5, id: \.self) { k in
                            clothCell(Catalog.stage(row * 5 + k + 1))
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
        .padding(Theme.gapL)
        .plank(Theme.cloth, radius: Theme.radiusL)
    }

    private func clothCell(_ cloth: Cloth) -> some View {
        let stars = app.progress.best[cloth.id] ?? 0
        let locked = !app.progress.isUnlocked(cloth.id)
        let pro = Catalog.isPro(cloth) && !app.isPro
        let dyed = stars > 0 ? app.progress.dyed[cloth.id] : nil
        return Button { app.open(cloth) } label: {
            VStack(spacing: 2) {
                ZStack {
                    ClothCanvas(cols: cloth.cols, rows: cloth.rows, looks: CellLook.thumbnail(cloth, dyed: dyed), detail: false)
                        .opacity(dyed == nil ? 0.55 : 1)
                    if pro || locked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .padding(5)
                            .background(Circle().fill(Theme.cloth))
                    }
                }
                Text(verbatim: "\(cloth.id)")
                    .font(Theme.label(12, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                HStack(spacing: 1) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: i < stars ? "star.fill" : "star")
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(i < stars ? Theme.gold : Theme.ink.opacity(0.4))
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressStyle())
        .disabled(locked && !pro)
        .accessibilityLabel(Text("第 \(cloth.id) 枚 \(cloth.displayName(locale))"))
        .accessibilityIdentifier("cloth.\(cloth.id)")
    }

    /// 次の布へ（下に固定）
    private var playBar: some View {
        let next = app.nextStage
        return Button { app.open(next) } label: {
            HStack(spacing: 12) {
                ClothCanvas(cols: next.cols, rows: next.rows, looks: CellLook.target(next), detail: false)
                    .frame(width: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text("第 \(next.id) 枚・\(next.limit) 手")
                        .font(Theme.label(12, weight: .heavy))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.95))
                    Text(verbatim: next.displayName(locale))
                        .font(Theme.title(20))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer()
                Text("染める")
                    .font(Theme.title(18))
                    .foregroundStyle(Theme.indigoDeep)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.cloth))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .indigoSlab(radius: Theme.radiusL)
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("main.play")
    }
}
