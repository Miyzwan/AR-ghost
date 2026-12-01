//
//  ProgressRules.swift
//  AR2
//

import Foundation

/// Rekor satu hantu.
struct GhostRecord: Codable, Equatable {
    var best = 0
    var stars = 0
}

/// Progres tersimpan: rekor per `Ghost.id` (JSON di `AppSettings.ghostRecords`) dan total XP
/// (`AppSettings.playerXP`).
struct SavedProgress: Equatable {
    var records: [String: GhostRecord]
    var xp: Int

    /// Hasil dekode terakhir. Home membaca rekor puluhan kali per render dari teks yang sama.
    private static var lastDecoded: (json: String, records: [String: GhostRecord])?

    static func decodeRecords(_ json: String) -> [String: GhostRecord] {
        if let cached = lastDecoded, cached.json == json { return cached.records }
        let records = json.data(using: .utf8).flatMap { try? JSONDecoder().decode([String: GhostRecord].self, from: $0) } ?? [:]
        lastDecoded = (json, records)
        return records
    }

    func encodedRecords() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(records) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}

/// Ringkasan satu ronde untuk layar hasil.
struct RoundSummary: Equatable {
    let ghostID: String
    let score: Int
    let outcome: RoundOutcome
    /// Bintang hantu ini setelah ronde (tertinggi sepanjang masa).
    let stars: Int
    let newStars: Int
    let isNewBest: Bool
    let xpGained: Int
    let levelBefore: Int
    let levelAfter: Int
    let rewards: [Cosmetic]
    /// `Ghost.id` yang baru terbuka karena ronde ini, sesuai urutan katalog.
    let newlyUnlocked: [String]
}

enum ProgressRules {
    /// Tahap k (indeks k−1) terbuka lewat ★ di tahap sebelumnya, level ≥ 2k − 1, atau cerita lama yang tamat.
    static func isUnlocked(index: Int, ids: [String], progress: SavedProgress, legacyCompleted: Set<String>) -> Bool {
        guard index > 0 else { return true }
        guard index < ids.count else { return false }
        let previous = ids[index - 1]
        if (progress.records[previous]?.stars ?? 0) >= 1 { return true }
        if PlayerProgress.level(forXP: progress.xp) >= requiredLevel(index: index) { return true }
        return legacyCompleted.contains(ids[index]) || legacyCompleted.contains(previous)
    }

    /// Level pemain yang membuka tahap di `index` tanpa bintang.
    static func requiredLevel(index: Int) -> Int {
        2 * index + 1
    }

    static func finishRound(
        ghostID: String,
        score: Int,
        outcome: RoundOutcome,
        ids: [String],
        progress: inout SavedProgress,
        legacyCompleted: Set<String>
    ) -> RoundSummary {
        let unlockedBefore = ids.indices.map { isUnlocked(index: $0, ids: ids, progress: progress, legacyCompleted: legacyCompleted) }
        let old = progress.records[ghostID] ?? GhostRecord()
        let stars = max(old.stars, RoundRules.stars(for: score))
        let isNewBest = score > old.best
        progress.records[ghostID] = GhostRecord(best: max(old.best, score), stars: stars)

        let levelBefore = PlayerProgress.level(forXP: progress.xp)
        let xpGained = PlayerProgress.roundXP(score: score, newStars: stars - old.stars, newBest: isNewBest)
        progress.xp += xpGained
        let levelAfter = PlayerProgress.level(forXP: progress.xp)

        let newlyUnlocked = ids.indices
            .filter { !unlockedBefore[$0] && isUnlocked(index: $0, ids: ids, progress: progress, legacyCompleted: legacyCompleted) }
            .map { ids[$0] }

        return RoundSummary(
            ghostID: ghostID,
            score: score,
            outcome: outcome,
            stars: stars,
            newStars: stars - old.stars,
            isNewBest: isNewBest,
            xpGained: xpGained,
            levelBefore: levelBefore,
            levelAfter: levelAfter,
            rewards: CosmeticCatalog.rewards(from: levelBefore, to: levelAfter),
            newlyUnlocked: newlyUnlocked
        )
    }

    /// XP awal untuk pengguna yang sudah menamatkan cerita di versi lama. Hanya sekali:
    /// pemanggil menyimpan `AppSettings.progressMigrated` bila ini mengembalikan `true`.
    @discardableResult
    static func migrateLegacy(_ progress: inout SavedProgress, legacyCompleted: Set<String>, alreadyMigrated: Bool) -> Bool {
        guard !alreadyMigrated else { return false }
        progress.xp += PlayerProgress.legacyXPPerStory * legacyCompleted.count
        return true
    }
}
