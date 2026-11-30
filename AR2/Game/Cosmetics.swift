//
//  Cosmetics.swift
//  AR2
//

import Foundation

enum CosmeticKind: CaseIterable {
    /// Gelar di bawah level pemain dan di foto.
    case title
    /// Bingkai foto jumpscare (`PhotoComposer`).
    case frame
    /// Warna partikel ledakan dan asap hantu.
    case aura
}

/// Hadiah kosmetik dari naik level. Semuanya digambar lewat kode, tanpa aset baru.
struct Cosmetic: Identifiable, Equatable {
    let id: String
    let kind: CosmeticKind
    let name: LocalizedStringResource
    /// Level pemain yang membukanya.
    let level: Int
    /// Emoji sudut bingkai (hanya `frame`).
    let symbol: String?
    /// RGB 0...1: warna aura, atau aksen gelar/bingkai.
    let color: SIMD3<Float>

    static func == (lhs: Cosmetic, rhs: Cosmetic) -> Bool {
        lhs.id == rhs.id
    }
}

enum CosmeticCatalog {
    private static let accent: SIMD3<Float> = [1, 0.55, 0.1]

    static let defaultTitle = Cosmetic(id: "title-scaredy", kind: .title, name: "Scaredy Newbie", level: 1, symbol: nil, color: accent)

    private static let titles: [(String, LocalizedStringResource)] = [
        ("title-spotter", "Ghost Spotter"), ("title-night-owl", "Night Owl"), ("title-boo-buster", "Boo Buster"),
        ("title-wrangler", "Spook Wrangler"), ("title-whisperer", "Ghost Whisperer"), ("title-hunter", "Haunt Hunter"),
        ("title-phantom-pal", "Phantom Pal"), ("title-guardian", "Grave Guardian"), ("title-master", "Ghost Master"),
        ("title-king", "King of the Graveyard"),
    ]

    private static let frames: [(String, LocalizedStringResource, String)] = [
        ("frame-pumpkin", "Pumpkin Frame", "🎃"), ("frame-graveyard", "Graveyard Frame", "🪦"), ("frame-pixel", "Pixel Frame", "👾"),
        ("frame-moon", "Moon Frame", "🌙"), ("frame-cobweb", "Cobweb Frame", "🕸️"), ("frame-candy", "Candy Frame", "🍬"),
        ("frame-bats", "Bats Frame", "🦇"), ("frame-potion", "Potion Frame", "🧪"), ("frame-skull", "Skull Frame", "💀"),
        ("frame-stars", "Stars Frame", "✨"),
    ]

    private static let auras: [(String, LocalizedStringResource, SIMD3<Float>)] = [
        ("aura-slime", "Slime Green Aura", [0.4, 1, 0.3]), ("aura-midnight", "Midnight Purple Aura", [0.6, 0.3, 1]),
        ("aura-gold", "Gold Aura", [1, 0.8, 0.2]), ("aura-ice", "Ice Blue Aura", [0.4, 0.8, 1]),
        ("aura-candy", "Candy Pink Aura", [1, 0.45, 0.75]), ("aura-ember", "Ember Orange Aura", [1, 0.5, 0.1]),
        ("aura-ghost", "Ghost White Aura", [0.95, 0.95, 1]), ("aura-toxic", "Toxic Lime Aura", [0.75, 1, 0]),
        ("aura-blood-moon", "Blood Moon Aura", [1, 0.15, 0.2]),
    ]

    /// Lv 2–30 bergantian: gelar → bingkai → aura → …
    static let all: [Cosmetic] = {
        var result = [defaultTitle]
        var counters = (title: 0, frame: 0, aura: 0)
        for level in 2...PlayerProgress.maxLevel {
            switch (level - 2) % 3 {
            case 0:
                let (id, name) = titles[counters.title]
                counters.title += 1
                result.append(Cosmetic(id: id, kind: .title, name: name, level: level, symbol: nil, color: accent))
            case 1:
                let (id, name, symbol) = frames[counters.frame]
                counters.frame += 1
                result.append(Cosmetic(id: id, kind: .frame, name: name, level: level, symbol: symbol, color: accent))
            default:
                let (id, name, color) = auras[counters.aura]
                counters.aura += 1
                result.append(Cosmetic(id: id, kind: .aura, name: name, level: level, symbol: nil, color: color))
            }
        }
        return result
    }()

    static func reward(forLevel level: Int) -> Cosmetic? {
        guard level >= 2 else { return nil }
        return all.first { $0.level == level }
    }

    /// Hadiah untuk level `from + 1 … to`.
    static func rewards(from: Int, to: Int) -> [Cosmetic] {
        guard to > from else { return [] }
        return ((from + 1)...to).compactMap { reward(forLevel: $0) }
    }

    static func cosmetic(withID id: String) -> Cosmetic? {
        all.first { $0.id == id }
    }
}
