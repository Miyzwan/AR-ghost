//
//  PlayerProgress.swift
//  AR2
//

import Foundation

/// Level pemain (Lv 1–30) dari total XP. Level tidak disimpan: selalu dihitung dari XP,
/// jadi tidak pernah turun dan tidak bisa tidak sinkron.
enum PlayerProgress {
    static let maxLevel = 30
    /// XP awal untuk pengguna lama, per cerita yang sudah tamat.
    static let legacyXPPerStory = 150

    struct Progress: Equatable {
        let level: Int
        /// XP yang sudah terkumpul di level ini.
        let current: Int
        /// XP yang dibutuhkan untuk naik dari level ini.
        let needed: Int

        var isMax: Bool { level == PlayerProgress.maxLevel }
    }

    /// XP untuk naik dari `level` ke `level + 1`.
    static func xpToNext(level: Int) -> Int {
        300 + 150 * (max(level, 1) - 1)
    }

    /// Total XP dari nol untuk mencapai `level`.
    static func totalXP(forLevel level: Int) -> Int {
        guard level > 1 else { return 0 }
        return (1..<level).reduce(0) { $0 + xpToNext(level: $1) }
    }

    static func level(forXP xp: Int) -> Int {
        var level = 1
        var remaining = max(xp, 0)
        while level < maxLevel, remaining >= xpToNext(level: level) {
            remaining -= xpToNext(level: level)
            level += 1
        }
        return level
    }

    static func progress(forXP xp: Int) -> Progress {
        let level = level(forXP: xp)
        let needed = xpToNext(level: level)
        guard level < maxLevel else { return Progress(level: level, current: needed, needed: needed) }
        return Progress(level: level, current: max(xp, 0) - totalXP(forLevel: level), needed: needed)
    }

    /// XP satu ronde: ikut main, skor, bintang baru, dan rekor baru. Kalah pun tetap dapat XP.
    static func roundXP(score: Int, newStars: Int, newBest: Bool) -> Int {
        50 + max(score, 0) / 10 + 100 * max(newStars, 0) + (newBest ? 50 : 0)
    }
}
