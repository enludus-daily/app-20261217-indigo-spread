import Foundation

/// 30 枚の布と日替わりの布
enum Catalog {
    static let freeCount = 10

    /// 布の名前（日本語・英語）
    static let names: [(ja: String, en: String)] = [
        ("はじめての手ぬぐい", "First Hand Towel"),
        ("二度づけのハンカチ", "Twice-Dipped Hanky"),
        ("糸しばりの巾着", "Tied Drawstring Bag"),
        ("小さなのれん", "Little Shop Curtain"),
        ("媒染のふきん", "Mordant Dish Cloth"),
        ("藍のエプロン", "Indigo Apron"),
        ("茜のランチョンマット", "Madder Placemat"),
        ("市場の風呂敷", "Market Wrapping Cloth"),
        ("職人の前掛け", "Craftsman's Apron"),
        ("夏祭りのはっぴ", "Festival Coat"),
        ("刈安のストール", "Golden Grass Stole"),
        ("墨流しの帯", "Ink-Flow Sash"),
        ("若竹のクッション", "Bamboo Cushion"),
        ("二重しばりの袋", "Double-Tied Pouch"),
        ("雨の日の傘袋", "Rainy Day Umbrella Bag"),
        ("旅の手ぬぐい", "Travel Towel"),
        ("工房ののれん", "Workshop Curtain"),
        ("藍甕の前掛け", "Vat Keeper's Apron"),
        ("夕焼けのショール", "Sunset Shawl"),
        ("深い藍の座布団", "Deep Indigo Cushion"),
        ("大きな風呂敷", "Grand Wrapping Cloth"),
        ("三色のタペストリー", "Three-Dye Tapestry"),
        ("古布のつぎあて", "Patchwork Remnant"),
        ("染め師の作務衣", "Dyer's Work Coat"),
        ("川さらしの反物", "River-Rinsed Bolt"),
        ("五色の旗", "Five-Dye Banner"),
        ("夜明けの藍", "Indigo at Dawn"),
        ("織り元の見本帳", "Weaver's Swatch"),
        ("春待ちの暖簾", "Spring Curtain"),
        ("親方の一反", "Master's Bolt"),
    ]

    static let stages: [Cloth] = StageData.stages.enumerated().map { i, seed in
        Cloth(id: i + 1, name: names[i].ja, nameEN: names[i].en, seed: seed)
    }

    static func stage(_ id: Int) -> Cloth { stages[max(0, min(stages.count - 1, id - 1))] }

    static func isPro(_ cloth: Cloth) -> Bool { !cloth.isDaily && cloth.id > freeCount }

    /// 日替わり：60 枚から日の番号で選ぶ（同じ日は同じ布）
    static func daily(day: Int) -> Cloth {
        let n = StageData.daily.count
        let i = ((day % n) + n) % n
        return Cloth(id: 1000 + i, name: "今日の布", nameEN: "Today's Cloth", seed: StageData.daily[i])
    }

    /// 2026-01-01 からの日数（端末の暦）
    static func dayNumber(for date: Date, calendar: Calendar = .current) -> Int {
        var c = DateComponents()
        c.year = 2026
        c.month = 1
        c.day = 1
        let origin = calendar.date(from: c) ?? Date(timeIntervalSince1970: 1_767_225_600)
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: origin), to: calendar.startOfDay(for: date)).day ?? 0
    }
}

extension Cloth {
    /// 言語に合わせた名前
    func displayName(_ locale: Locale) -> String {
        (locale.language.languageCode?.identifier ?? "en") == "ja" ? name : nameEN
    }
}
