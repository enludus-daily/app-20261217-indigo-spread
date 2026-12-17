import SwiftUI

/// 白木の染め工房。上に干された生成りの布、下に藍の甕と陶の壺の列。
/// 地は白木（暖かい生成り）、主役は藍の深い青、差し色は茜。雪は出さない。
enum Theme {
    // 工房（白木の板）
    static let woodTop = Color(hex: 0xF5EEE2)
    static let woodBottom = Color(hex: 0xE7DAC4)
    static let woodLine = Color(hex: 0xD9C8AC)
    static let beam = Color(hex: 0xB89468)
    static let beamDark = Color(hex: 0x8C6A45)

    // 布（生成り）
    static let cloth = Color(hex: 0xF7F2E7)
    static let weave = Color(hex: 0xE2D7C2)
    static let thread = Color(hex: 0xFFFDF8)
    static let clothEdge = Color(hex: 0xD6C9B1)

    // 陶の壺
    static let clay = Color(hex: 0xC9B79C)
    static let clayDark = Color(hex: 0x8F7B5F)
    static let clayGlaze = Color(hex: 0xE9DFCD)
    static let iron = Color(hex: 0x4A4744)

    // 文字（明るい地の上は濃い色だけ。小さい灰色は使わない）
    static let ink = Color(hex: 0x1C2A44)
    static let inkSoft = Color(hex: 0x37425A)
    static let indigo = Color(hex: 0x24427A)
    static let indigoDeep = Color(hex: 0x172E57)
    static let madder = Color(hex: 0xA8413A)
    static let madderDeep = Color(hex: 0x7A2626)
    static let gold = Color(hex: 0xC4931C)

    // 角丸の段階（布は角を立てる。札・壺だけ丸い）
    static let radiusS: CGFloat = 6
    static let radiusM: CGFloat = 12
    static let radiusL: CGFloat = 18
    // 余白の段階
    static let gapS: CGFloat = 6
    static let gapM: CGFloat = 12
    static let gapL: CGFloat = 20

    /// 見出し：染め札の文字（詰めた太い字）
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy).width(.condensed) }
    /// 数字（手数・割合）
    static func numeral(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .serif) }
    /// ラベル
    static func label(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font { .system(size: size, weight: weight) }

    static func workshop() -> LinearGradient {
        LinearGradient(colors: [woodTop, woodBottom], startPoint: .top, endPoint: .bottom)
    }

    // MARK: - 染料

    /// 染料（0 藍・1 茜・2 刈安の黄・3 墨・4 若竹）。濃さは 1〜3 段
    static func dye(_ c: Int, depth: Int) -> Color {
        let table: [[UInt32]] = [
            [0x5A7DB3, 0x2F5089, 0x152B55],
            [0xD4705F, 0xA8413A, 0x6F2222],
            [0xE6BE4C, 0xC4931C, 0x8A600C],
            [0x8E8A86, 0x585452, 0x2B2928],
            [0x76A982, 0x467C57, 0x264B33],
        ]
        let row = table[max(0, min(table.count - 1, c))]
        return Color(hex: row[max(0, min(2, depth - 1))])
    }

    /// まだ染まっていないマスの下染め（淡い色）
    static func pale(_ c: Int) -> Color {
        let table: [UInt32] = [0xC4D3EA, 0xF0C9C0, 0xF3E1A8, 0xD8D3CC, 0xCCE2CF]
        return Color(hex: table[max(0, min(table.count - 1, c))])
    }

    static func dyeName(_ c: Int) -> LocalizedStringKey {
        switch c {
        case 0: "藍"
        case 1: "茜"
        case 2: "刈安"
        case 3: "墨"
        default: "若竹"
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// 押したときに少し沈む
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .offset(y: configuration.isPressed ? 1.5 : 0)
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// 白木の板（札・パネル）：角を少し丸め、木目の細い線と下の影
struct Plank: ViewModifier {
    var fill: Color
    var radius: CGFloat

    func body(content: Content) -> some View {
        content.background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(fill)
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .stroke(Theme.woodLine, lineWidth: 1)
                )
                .shadow(color: Theme.beamDark.opacity(0.18), radius: 0, x: 0, y: 2)
                .allowsHitTesting(false)
        )
    }
}

/// 藍で染めた札（強いボタン）
struct IndigoSlab: ViewModifier {
    var fill: Color = Theme.indigo
    var radius: CGFloat = Theme.radiusM

    func body(content: Content) -> some View {
        content.background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(fill)
                .overlay(
                    // 布目のような細い横線
                    Canvas { ctx, s in
                        var y: CGFloat = 3
                        while y < s.height {
                            ctx.fill(Path(CGRect(x: 0, y: y, width: s.width, height: 0.6)), with: .color(.white.opacity(0.07)))
                            y += 3
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                )
                .shadow(color: Theme.indigoDeep.opacity(0.35), radius: 0, x: 0, y: 3)
                .allowsHitTesting(false)
        )
    }
}

extension View {
    func plank(_ fill: Color = Theme.cloth, radius: CGFloat = Theme.radiusM) -> some View {
        modifier(Plank(fill: fill, radius: radius))
    }

    func indigoSlab(_ fill: Color = Theme.indigo, radius: CGFloat = Theme.radiusM) -> some View {
        modifier(IndigoSlab(fill: fill, radius: radius))
    }
}

/// 工房の壁（白木の縦板）。止まった絵
struct WorkshopBackdrop: View {
    var body: some View {
        Canvas { ctx, s in
            ctx.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(
                Gradient(colors: [Theme.woodTop, Theme.woodBottom]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
            let plank: CGFloat = 46
            var x: CGFloat = plank
            var k = 0
            while x < s.width {
                ctx.fill(Path(CGRect(x: x, y: 0, width: 1, height: s.height)), with: .color(Theme.woodLine.opacity(0.7)))
                // 木目
                let gx = x - plank * 0.5 + CGFloat((k * 7) % 11) - 5
                var g = Path()
                g.move(to: CGPoint(x: gx, y: 0))
                g.addCurve(to: CGPoint(x: gx + 3, y: s.height),
                           control1: CGPoint(x: gx + 6, y: s.height * 0.3),
                           control2: CGPoint(x: gx - 5, y: s.height * 0.7))
                ctx.stroke(g, with: .color(Theme.woodLine.opacity(0.35)), lineWidth: 0.8)
                x += plank
                k += 1
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
