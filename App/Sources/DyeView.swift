import SwiftUI

/// 1 枚の画面（ナビゲーションから開く）
struct DyeScreen: View {
    let cloth: Cloth
    @State private var model: DyeModel

    init(cloth: Cloth) {
        self.cloth = cloth
        _model = State(initialValue: DyeModel(cloth: cloth))
    }

    var body: some View {
        DyeView(model: model)
    }
}

/// 染める画面：上に布の名前・お手本・残りの手数、まん中に竿に干した布、下に壺の列（1 列）
struct DyeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var hSize
    @Environment(\.locale) private var locale
    let model: DyeModel

    private var d: Dyeing { model.dyeing }
    private var cloth: Cloth { model.cloth }
    private var wide: Bool { hSize == .regular }

    var body: some View {
        ZStack {
            WorkshopBackdrop()
            if wide {
                HStack(alignment: .top, spacing: 24) {
                    VStack(spacing: 8) {
                        header
                        board.frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(maxWidth: .infinity)
                    sidePanel
                        .frame(width: 340)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
            } else {
                VStack(spacing: 6) {
                    header
                        .padding(.horizontal, 14)
                        .padding(.top, 4)
                    statusLine
                        .padding(.horizontal, 14)
                    board
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { potRow }
            }
            if d.isOver {
                ResultPanel(model: model)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { model.calm = app.options.calm }
        .onChange(of: d.isOver) { _, over in
            guard over, !model.recorded, !app.options.demo, app.options.screenshotScene == nil else { return }
            model.recorded = true
            app.finish(d)
        }
    }

    // MARK: - 上

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40)
                    .plank(radius: 20)
            }
            .accessibilityLabel(Text("もどる"))
            .accessibilityIdentifier("dye.back")
            VStack(alignment: .leading, spacing: 2) {
                Text(cloth.isDaily ? LocalizedStringKey("今日の布") : LocalizedStringKey("第 \(cloth.id) 枚"))
                    .font(Theme.label(12, weight: .bold))
                    .foregroundStyle(Theme.madder)
                Text(verbatim: cloth.displayName(locale))
                    .font(Theme.title(wide ? 28 : 22))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let tip {
                    Text(tip)
                        .font(Theme.label(12, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .lineLimit(3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !wide { targetCard(width: 82) }
        }
    }

    /// 新しい決まりが出る布でだけ、ひとこと
    private var tip: LocalizedStringKey? {
        switch cloth.id {
        case 1: "壺を選ぶと、左上の染みがその色になって広がる。"
        case 2: "お手本の濃い所まで広がったら、同じ壺をもう一度。"
        case 3: "糸で縛った所（絞り）は染まらない。回り道を読む。"
        case 5: "媒染は手数を使わず、まだの所の色を 1 つずらす。"
        default: nil
        }
    }

    /// お手本（染め上がりの見本）
    private func targetCard(width: CGFloat) -> some View {
        VStack(spacing: 3) {
            ClothCanvas(cols: cloth.cols, rows: cloth.rows, looks: CellLook.target(cloth), detail: false)
                .equatable()
                .frame(width: width)
            Text("お手本")
                .font(Theme.label(11, weight: .heavy))
                .foregroundStyle(Theme.ink)
        }
        .padding(6)
        .plank(radius: Theme.radiusS)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("お手本"))
        .accessibilityIdentifier("dye.target")
    }

    /// 残りの手数と、星の 3 つの条件（1 行。広い画面では 2 段）
    @ViewBuilder
    private var statusLine: some View {
        if wide {
            VStack(alignment: .leading, spacing: 8) {
                movesLabel
                HStack(spacing: 6) { goals }
            }
        } else {
            HStack(alignment: .center, spacing: 10) {
                movesLabel
                Spacer(minLength: 0)
                goals
            }
        }
    }

    @ViewBuilder
    private var goals: some View {
        goalChip(LocalizedStringKey("染めきる"), on: d.finished)
        goalChip(LocalizedStringKey("お手本 8 割"), on: d.finished && d.matchesPattern)
        goalChip(LocalizedStringKey("2 手残す"), on: d.movesLeft >= 2)
    }

    private var movesLabel: some View {
        HStack(alignment: .center, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("残り")
                    .font(Theme.label(12, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(verbatim: "\(d.movesLeft)")
                    .font(Theme.numeral(26))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(d.movesLeft <= 2 ? Theme.madder : Theme.indigoDeep)
                Text("手")
                    .font(Theme.label(12, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }
            .fixedSize()
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("dye.moves")
        }
    }

    private func goalChip(_ title: LocalizedStringKey, on: Bool) -> some View {
        HStack(spacing: 3) {
            Image(systemName: "star.fill")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(on ? Theme.gold : Theme.ink.opacity(0.45))
            Text(title)
                .font(Theme.label(11, weight: .bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .plank(radius: Theme.radiusS)
    }

    // MARK: - まん中（竿に干した布）

    private var board: some View {
        GeometryReader { proxy in
            let poleH: CGFloat = 18
            let avail = CGSize(width: proxy.size.width - (wide ? 0 : 16), height: proxy.size.height - poleH - 10)
            let cs = floor(min(avail.width / CGFloat(cloth.cols), avail.height / CGFloat(cloth.rows)))
            let size = CGSize(width: cs * CGFloat(cloth.cols), height: cs * CGFloat(cloth.rows))
            VStack(spacing: 0) {
                ZStack {
                    HangingPole()
                    HStack {
                        ClothPin()
                        Spacer()
                        ClothPin()
                        Spacer()
                        ClothPin()
                    }
                    .frame(width: max(0, size.width - 24))
                    .offset(y: 8)
                }
                .frame(width: min(proxy.size.width, size.width + 40), height: poleH)
                .zIndex(1)
                clothFace(size: size, cs: cs)
                    .shadow(color: Theme.beamDark.opacity(0.25), radius: 6, x: 0, y: 4)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: wide ? .center : .top)
        }
    }

    @ViewBuilder
    private func clothFace(size: CGSize, cs: CGFloat) -> some View {
        Group {
            if model.spreadStart != nil {
                TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
                    canvas(progress: model.progress(at: tl.date))
                }
            } else {
                canvas(progress: 1)
            }
        }
        .frame(width: size.width, height: size.height)
        .phaseAnimator([1.0, 0.985, 1.0], trigger: model.deepenPulse) { v, s in v.scaleEffect(s) }
        .phaseAnimator([0.0, 3.0, 0.0], trigger: model.mordantPulse) { v, r in v.rotationEffect(.degrees(r), anchor: .top) }
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { p in
            let c = Int(p.x / cs), r = Int(p.y / cs)
            guard c >= 0, c < cloth.cols, r >= 0, r < cloth.rows else { return }
            model.tapCell(r * cloth.cols + c)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("布 \(d.state.count)/\(cloth.dyeable) マス"))
        .accessibilityIdentifier("dye.cloth")
    }

    private func canvas(progress: Double) -> some View {
        ClothCanvas(cols: cloth.cols, rows: cloth.rows,
                    looks: CellLook.looks(d, wave: model.wave, waveMax: model.waveMax, progress: progress),
                    fabric: app.fabric)
    }

    // MARK: - 下（壺の列）

    private var potRow: some View {
        HStack(alignment: .bottom, spacing: 4) {
            undoButton
            ForEach(0..<cloth.colors, id: \.self) { c in
                potButton(c)
            }
            if cloth.mordants > 0 { mordantButton }
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity)
        .background(
            Theme.woodBottom
                .overlay(alignment: .top) { Rectangle().fill(Theme.beam).frame(height: 3) }
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        )
    }

    private var sidePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            targetCard(width: 200)
                .frame(maxWidth: .infinity)
            statusLine
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 12) {
                ForEach(0..<cloth.colors, id: \.self) { c in potButton(c) }
                if cloth.mordants > 0 { mordantButton }
            }
            Spacer(minLength: 0)
            undoButton.frame(maxWidth: .infinity)
        }
    }

    private func potButton(_ c: Int) -> some View {
        let current = c == d.state.cur
        let deepest = d.state.depth.max() ?? 1
        let gain = d.gain(c)
        return Button { model.choose(c) } label: {
            VStack(spacing: 2) {
                (current ? Text("重ねる") : Text(verbatim: app.settings.showGain ? "+\(gain)" : " "))
                    .font(Theme.label(11, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(current ? Theme.madder : (gain > 0 ? Theme.ink : Theme.ink.opacity(0.55)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                DyePot(color: c, depth: current ? min(3, deepest + 1) : 2, current: current)
                    .frame(width: wide ? 64 : 46, height: wide ? 58 : 44)
                Text(Theme.dyeName(c))
                    .font(Theme.label(11, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
        }
        .buttonStyle(PressStyle())
        .disabled(d.isOver)
        .offset(x: model.shakingPot == c ? -5 : 0)
        .animation(model.calm ? nil : .spring(response: 0.08, dampingFraction: 0.15), value: model.shakingPot)
        .accessibilityLabel(Text(Theme.dyeName(c)))
        .accessibilityIdentifier("main.dye.\(c)")
    }

    private var mordantButton: some View {
        Button { model.mordant() } label: {
            VStack(spacing: 2) {
                Text(verbatim: "×\(d.mordantsLeft)")
                    .font(Theme.label(11, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                MordantPot()
                    .frame(width: wide ? 64 : 46, height: wide ? 58 : 44)
                Text("媒染")
                    .font(Theme.label(11, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
            .opacity(d.canMordant ? 1 : 0.45)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(Text("媒染"))
        .accessibilityIdentifier("main.mordant")
    }

    private var undoButton: some View {
        Button { undo() } label: {
            VStack(spacing: 3) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 17, weight: .bold))
                Text("もどす")
                    .font(Theme.label(11, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(undoNote)
                    .font(Theme.label(9, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 70)
            .plank(radius: Theme.radiusS)
        }
        .buttonStyle(PressStyle())
        .disabled(!model.canUndo)
        .opacity(model.canUndo ? 1 : 0.5)
        .accessibilityIdentifier("main.undo")
    }

    private var undoNote: LocalizedStringKey {
        if model.undoUsed { return "使った" }
        if app.isPro { return "1 枚に 1 回" }
        return app.progress.undoTrialUsed ? "Pro" : "お試し 1 回"
    }

    private func undo() {
        guard model.canUndo else { return }
        if !app.canUndoTrial {
            app.showPaywall = true
            return
        }
        app.useUndoTrial()
        model.undo()
    }
}

/// 陶の壺（上から染料の面が見える）
struct DyePot: View {
    let color: Int
    var depth = 2
    var current = false

    var body: some View {
        Canvas { ctx, s in
            let w = s.width, h = s.height
            // 胴
            var body = Path()
            body.move(to: CGPoint(x: w * 0.12, y: h * 0.3))
            body.addCurve(to: CGPoint(x: w * 0.3, y: h * 0.98), control1: CGPoint(x: w * 0.0, y: h * 0.62), control2: CGPoint(x: w * 0.12, y: h * 0.92))
            body.addLine(to: CGPoint(x: w * 0.7, y: h * 0.98))
            body.addCurve(to: CGPoint(x: w * 0.88, y: h * 0.3), control1: CGPoint(x: w * 0.88, y: h * 0.92), control2: CGPoint(x: w * 1.0, y: h * 0.62))
            body.closeSubpath()
            ctx.fill(body, with: .linearGradient(Gradient(colors: [Theme.clayGlaze, Theme.clay, Theme.clayDark]),
                                                 startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: w, y: h)))
            // 口
            let rim = CGRect(x: w * 0.08, y: h * 0.16, width: w * 0.84, height: h * 0.28)
            ctx.fill(Path(ellipseIn: rim), with: .color(Theme.clayDark))
            ctx.fill(Path(ellipseIn: rim.insetBy(dx: w * 0.06, dy: h * 0.04)), with: .color(Theme.dye(color, depth: depth)))
            // 面の光
            ctx.fill(Path(ellipseIn: CGRect(x: w * 0.3, y: h * 0.22, width: w * 0.22, height: h * 0.06)), with: .color(.white.opacity(0.35)))
            if current {
                ctx.stroke(Path(ellipseIn: rim.insetBy(dx: -1.5, dy: -1.5)), with: .color(Theme.madder), lineWidth: 2.2)
            }
        }
        .accessibilityHidden(true)
    }
}

/// 媒染の鉄の甕
struct MordantPot: View {
    var body: some View {
        Canvas { ctx, s in
            let w = s.width, h = s.height
            let bodyRect = CGRect(x: w * 0.1, y: h * 0.28, width: w * 0.8, height: h * 0.68)
            ctx.fill(Path(roundedRect: bodyRect, cornerRadius: w * 0.22), with: .color(Theme.iron))
            let rim = CGRect(x: w * 0.06, y: h * 0.16, width: w * 0.88, height: h * 0.26)
            ctx.fill(Path(ellipseIn: rim), with: .color(Color(hex: 0x2E2C2A)))
            // 色が 1 つずつずれる印（4 つの点を輪に）
            let center = CGPoint(x: w * 0.5, y: h * 0.64)
            for k in 0..<4 {
                let a = Double(k) / 4 * 2 * .pi - .pi / 2
                let p = CGPoint(x: center.x + CGFloat(cos(a)) * w * 0.2, y: center.y + CGFloat(sin(a)) * h * 0.18)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7)), with: .color(Theme.dye(k, depth: 1)))
            }
            var arc = Path()
            arc.addArc(center: center, radius: w * 0.2, startAngle: .degrees(-60), endAngle: .degrees(20), clockwise: false)
            ctx.stroke(arc, with: .color(.white.opacity(0.7)), lineWidth: 1.2)
        }
        .accessibilityHidden(true)
    }
}
