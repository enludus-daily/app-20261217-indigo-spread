import SwiftUI

/// 1 マスの見え方
enum CellLook: Equatable, Sendable {
    /// 絞り（糸で縛った所。白く残る）
    case bound
    /// まだ染まっていない（下染めの淡い色）
    case pale(Int)
    /// 染まった（色・濃さ）。amount は 0〜1（広がる途中）
    case dyed(Int, Int, Double)
}

extension CellLook {
    /// 染め上がった布は藍で仕上がる（重ねた回数のぶん濃く出る）。お手本・物干しも藍の濃さで描く
    static let finishColor = 0

    /// 染めている途中の布（染め上がったら藍の濃さで）
    static func looks(_ d: Dyeing, wave: [Int: Int] = [:], waveMax: Int = 0, progress: Double = 1) -> [CellLook] {
        let s = d.state
        let color = d.finished ? finishColor : s.cur
        return (0..<d.cloth.count).map { i in
            if d.cloth.isBound(i) { return .bound }
            if s.stain[i] {
                var a = 1.0
                if let rank = wave[i], progress < 1 {
                    // 広がった順に、縁からにじむ
                    let span = Double(max(1, waveMax + 1))
                    a = max(0, min(1, progress * (span + 1.5) - Double(rank)))
                }
                return .dyed(color, s.depth[i], a)
            }
            return .pale(s.color[i])
        }
    }

    /// お手本（染め上がりの見本）
    static func target(_ c: Cloth) -> [CellLook] {
        (0..<c.count).map { i in c.isBound(i) ? .bound : .dyed(finishColor, c.target[i], 1) }
    }

    /// 物干しの小さな絵：染め上げた布はその濃さで、まだの布は下染めのまま
    static func thumbnail(_ c: Cloth, dyed: DyedCloth?) -> [CellLook] {
        if let dyed {
            let depth = dyed.depthList
            return (0..<c.count).map { i in
                c.isBound(i) || i >= depth.count ? .bound : .dyed(finishColor, max(1, depth[i]), 1)
            }
        }
        return (0..<c.count).map { i in c.isBound(i) ? .bound : .pale(c.cells[i]) }
    }
}

/// 布を Canvas で描く（布目・にじみ・絞りの糸）。止まっている間は描き直さない
struct ClothCanvas: View, Equatable {
    let cols: Int
    let rows: Int
    let looks: [CellLook]
    var fabric: Fabric = .cotton
    /// 小さな絵では布目を省く
    var detail = true

    var body: some View {
        Canvas { ctx, size in
            ClothPainter.draw(&ctx, size: size, cols: cols, rows: rows, looks: looks, fabric: fabric, detail: detail)
        }
        .aspectRatio(CGFloat(cols) / CGFloat(rows), contentMode: .fit)
        .accessibilityHidden(true)
    }
}

enum ClothPainter {
    static func draw(_ ctx: inout GraphicsContext, size: CGSize, cols: Int, rows: Int, looks: [CellLook], fabric: Fabric, detail: Bool) {
        let cs = min(size.width / CGFloat(cols), size.height / CGFloat(rows))
        let w = cs * CGFloat(cols), h = cs * CGFloat(rows)
        let ox = (size.width - w) / 2, oy = (size.height - h) / 2
        let whole = CGRect(x: ox, y: oy, width: w, height: h)
        ctx.fill(Path(whole), with: .color(Theme.cloth))

        func rect(_ i: Int) -> CGRect {
            CGRect(x: ox + CGFloat(i % cols) * cs, y: oy + CGFloat(i / cols) * cs, width: cs, height: cs)
        }
        func isDyed(_ i: Int) -> Bool {
            if case .dyed(_, _, let a) = looks[i], a >= 1 { return true }
            return false
        }

        // 1. 下染めの淡いしみ・絞り
        for i in 0..<min(looks.count, cols * rows) {
            let r = rect(i)
            switch looks[i] {
            case .pale(let c):
                ctx.fill(Path(roundedRect: r.insetBy(dx: cs * 0.08, dy: cs * 0.08), cornerRadius: cs * 0.36), with: .color(Theme.pale(c)))
            case .bound:
                drawBound(&ctx, r, cs: cs, detail: detail)
            case .dyed(_, _, let a) where a < 1:
                // 広がる途中：下に淡い布、まん中から丸くしみる
                ctx.fill(Path(roundedRect: r.insetBy(dx: cs * 0.08, dy: cs * 0.08), cornerRadius: cs * 0.36), with: .color(Theme.cloth))
            default:
                break
            }
        }
        // 2. 染み（となり同士が切れ目なくつながるよう、少し大きく塗る）
        for i in 0..<min(looks.count, cols * rows) {
            guard case .dyed(let c, let d, let a) = looks[i] else { continue }
            let r = rect(i)
            if a >= 1 {
                ctx.fill(Path(r.insetBy(dx: -0.4, dy: -0.4)), with: .color(Theme.dye(c, depth: d)))
            } else if a > 0 {
                let k = (1 - a) * cs * 0.5
                ctx.fill(Path(roundedRect: r.insetBy(dx: k, dy: k), cornerRadius: cs * 0.5 * (1 - a)),
                         with: .color(Theme.dye(c, depth: d).opacity(0.4 + 0.6 * a)))
            }
        }
        // 3. にじみ：染みの縁から外へ、うすい色がにじむ
        if detail {
            for i in 0..<min(looks.count, cols * rows) where isDyed(i) {
                guard case .dyed(let c, _, _) = looks[i] else { continue }
                let r = rect(i)
                let col = Theme.dye(c, depth: 1).opacity(0.24)
                let bleed = max(1.5, cs * 0.12)
                let row = i / cols, cc = i % cols
                if row > 0, !isDyed(i - cols), !isBound(looks[i - cols]) {
                    ctx.fill(Path(roundedRect: CGRect(x: r.minX + 1, y: r.minY - bleed, width: r.width - 2, height: bleed), cornerRadius: bleed / 2), with: .color(col))
                }
                if row < rows - 1, !isDyed(i + cols), !isBound(looks[i + cols]) {
                    ctx.fill(Path(roundedRect: CGRect(x: r.minX + 1, y: r.maxY, width: r.width - 2, height: bleed), cornerRadius: bleed / 2), with: .color(col))
                }
                if cc > 0, !isDyed(i - 1), !isBound(looks[i - 1]) {
                    ctx.fill(Path(roundedRect: CGRect(x: r.minX - bleed, y: r.minY + 1, width: bleed, height: r.height - 2), cornerRadius: bleed / 2), with: .color(col))
                }
                if cc < cols - 1, !isDyed(i + 1), !isBound(looks[i + 1]) {
                    ctx.fill(Path(roundedRect: CGRect(x: r.maxX, y: r.minY + 1, width: bleed, height: r.height - 2), cornerRadius: bleed / 2), with: .color(col))
                }
            }
        }
        // 4. 布目
        if detail { drawWeave(&ctx, whole, fabric: fabric) }
        // 5. 布の縁
        ctx.stroke(Path(whole), with: .color(Theme.clothEdge), lineWidth: detail ? 1.5 : 0.8)
    }

    private static func isBound(_ l: CellLook) -> Bool {
        if case .bound = l { return true }
        return false
    }

    /// 絞り：白く残った小さな山と、巻いた糸
    private static func drawBound(_ ctx: inout GraphicsContext, _ r: CGRect, cs: CGFloat, detail: Bool) {
        let c = CGPoint(x: r.midX, y: r.midY)
        let rad = cs * 0.34
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - rad, y: c.y - rad, width: rad * 2, height: rad * 2)), with: .color(Theme.thread))
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - rad, y: c.y - rad, width: rad * 2, height: rad * 2)),
                   with: .color(Theme.clothEdge), lineWidth: max(0.6, cs * 0.04))
        guard detail else { return }
        // 糸の巻き（斜めの 3 本）
        for k in -1...1 {
            var p = Path()
            let dy = CGFloat(k) * cs * 0.12
            p.move(to: CGPoint(x: c.x - rad * 0.8, y: c.y + dy + rad * 0.25))
            p.addLine(to: CGPoint(x: c.x + rad * 0.8, y: c.y + dy - rad * 0.25))
            ctx.stroke(p, with: .color(Theme.madder.opacity(0.75)), style: StrokeStyle(lineWidth: max(0.8, cs * 0.05), lineCap: .round))
        }
    }

    /// 布目：綿は細かい格子、麻は太くて不ぞろい、絹は細い斜めの光
    private static func drawWeave(_ ctx: inout GraphicsContext, _ r: CGRect, fabric: Fabric) {
        let step: CGFloat = fabric == .linen ? 4.5 : (fabric == .silk ? 2.2 : 3)
        let light = Color.white.opacity(fabric == .silk ? 0.10 : 0.16)
        let dark = Color.black.opacity(fabric == .linen ? 0.07 : 0.04)
        var x = r.minX + step / 2
        var k = 0
        while x < r.maxX {
            let wv: CGFloat = fabric == .linen ? (k % 3 == 0 ? 1.4 : 0.8) : 0.6
            ctx.fill(Path(CGRect(x: x, y: r.minY, width: wv, height: r.height)), with: .color(k % 2 == 0 ? light : dark))
            x += step
            k += 1
        }
        var y = r.minY + step / 2
        k = 0
        while y < r.maxY {
            let wv: CGFloat = fabric == .linen ? (k % 4 == 1 ? 1.3 : 0.7) : 0.6
            ctx.fill(Path(CGRect(x: r.minX, y: y, width: r.width, height: wv)), with: .color(k % 2 == 0 ? dark : light))
            y += step
            k += 1
        }
        if fabric == .silk {
            ctx.fill(Path(r), with: .linearGradient(
                Gradient(colors: [.white.opacity(0), .white.opacity(0.16), .white.opacity(0)]),
                startPoint: CGPoint(x: r.minX, y: r.minY), endPoint: CGPoint(x: r.maxX, y: r.maxY)))
        }
    }
}

/// 竿に干された布（上に竹の竿と洗濯ばさみ）
struct HangingPole: View {
    var body: some View {
        Canvas { ctx, s in
            let y = s.height * 0.5
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: y - 4, width: s.width, height: 8), cornerRadius: 4), with: .color(Theme.beam))
            ctx.fill(Path(CGRect(x: 0, y: y - 4, width: s.width, height: 2)), with: .color(.white.opacity(0.3)))
            // 竹の節
            var x: CGFloat = 40
            while x < s.width {
                ctx.fill(Path(CGRect(x: x, y: y - 4, width: 2, height: 8)), with: .color(Theme.beamDark))
                x += 90
            }
        }
        .frame(height: 14)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 布の上の木の洗濯ばさみ
struct ClothPin: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(Theme.beamDark)
            .frame(width: 8, height: 20)
            .overlay(Rectangle().fill(Theme.beam).frame(width: 2, height: 16))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
