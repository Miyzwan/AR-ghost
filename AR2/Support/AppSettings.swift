//
//  AppSettings.swift
//  AR2
//

import Foundation

// Kunci UserDefaults yang dipakai bersama oleh @AppStorage di view dan oleh SoundManager.
enum AppSettings {
    static let musicEnabled = "settings.musicEnabled"
    static let soundEffectsEnabled = "settings.soundEffectsEnabled"
    static let hapticsEnabled = "settings.hapticsEnabled"
    static let hasSeenOnboarding = "hasSeenOnboarding"
    /// `Ghost.id` yang dipilih di Home.
    static let selectedGhost = "selectedGhost"
    /// `Ghost.id` yang ceritanya sudah selesai, dipisah koma (lihat `StoryCompletion`).
    static let completedStories = "completedStories"
    /// Rekor per hantu, JSON `[Ghost.id: GhostRecord]` (lihat `SavedProgress`).
    static let ghostRecords = "ghostRecords"
    /// Total XP pemain; level dihitung dari sini (`PlayerProgress`).
    static let playerXP = "playerXP"
    /// `Cosmetic.id` yang sedang dipakai; string kosong berarti tanpa bingkai/aura.
    static let equippedTitle = "equippedTitle"
    static let equippedFrame = "equippedFrame"
    static let equippedAura = "equippedAura"
    static let hasSeenRoundTutorial = "hasSeenRoundTutorial"
    static let jumpscareEnabled = "settings.jumpscareEnabled"
    /// XP awal dari cerita lama sudah diberikan.
    static let progressMigrated = "progressMigrated"

    /// Pengguna versi lama mendapat XP awal 150 per cerita yang sudah tamat. Hanya sekali.
    static func migrateProgress() {
        let defaults = UserDefaults.standard
        var progress = SavedProgress(records: [:], xp: defaults.integer(forKey: playerXP))
        let legacy = StoryCompletion.ids(in: defaults.string(forKey: completedStories) ?? "")
        guard ProgressRules.migrateLegacy(&progress, legacyCompleted: legacy, alreadyMigrated: defaults.bool(forKey: progressMigrated)) else { return }
        defaults.set(progress.xp, forKey: playerXP)
        defaults.set(true, forKey: progressMigrated)
    }

    /// Nilai awal sebelum pengguna mengubah apa pun.
    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            musicEnabled: true,
            soundEffectsEnabled: true,
            hapticsEnabled: true,
            jumpscareEnabled: true,
            equippedTitle: CosmeticCatalog.defaultTitle.id,
        ])
    }
}
