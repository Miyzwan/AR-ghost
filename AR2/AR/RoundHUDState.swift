//
//  RoundHUDState.swift
//  AR2
//

import Foundation

/// Kenapa ronde sedang berhenti.
enum PauseReason: Equatable {
    /// Tombol ⏸, sheet terbuka, atau aplikasi ke latar belakang. Lanjut lewat menu jeda.
    case menu
    /// Wajah (atau bidang) hilang dari kamera. Lanjut sendiri saat terlacak lagi.
    case trackingLost
    /// Hantu di telapak tetapi tangan belum terlihat.
    case needsHand
}

/// Cara chip perintah pergi saat perintahnya selesai.
enum ChipExit: Equatable {
    /// Berhasil: membesar, berkedip putih, lalu hilang.
    case pop
    /// Jebakan dilewati: meleleh turun.
    case melt
    /// Meleset: memudar biasa.
    case fade
}

/// Semua yang ditampilkan HUD ronde, dalam satu nilai supaya SwiftUI hanya menggambar ulang
/// saat ada yang berubah (diperbarui paling sering ~30×/detik).
struct RoundHUDState: Equatable {
    var isActive = false
    var score = 0
    var hearts = RoundRules.hearts
    var multiplier = 1
    var completed = 0
    /// Perintah yang tampil di chip.
    var command: Command?
    /// Sisa waktu perintah, 0...1.
    var timeFraction = 0.0
    /// 0...1 menuju gestur yang diminta (mengisi chip).
    var gestureProgress = 0.0
    /// Hitung mundur 3, 2, 1.
    var countdown: Int?
    var pauseReason: PauseReason?
    /// Pemicu haptic dan animasi.
    var missCount = 0
    var successCount = 0
    var jumpscareCount = 0
    var lastPoints = 0
    /// Naik setiap kali jurus (atau "hmph") dimainkan: pemicu getaran, guncangan, dan angka.
    var reactionCount = 0
    var lastReaction: ReactionEffect?
    /// Kekuatan getaran efek terakhir, 0...1 (naik mengikuti kombo).
    var hapticIntensity = 0.6
    /// Naik saat pengali kombo naik: pemicu banner "COMBO".
    var comboUpCount = 0
    var chipExit: ChipExit = .fade
    var tutorialLine: LocalizedStringResource?
    var introLine: LocalizedStringResource?

    var isPaused: Bool { pauseReason != nil }

    /// Jurus (atau "hmph") baru dimainkan: pemicu getaran, guncangan, angka, chip, dan banner.
    /// Pengali ikut diperbarui di sini, karena banner kombo dibaca sebelum `syncHUD` berikutnya.
    mutating func recordReaction(_ effect: ReactionEffect, multiplier: Int, comboUp: Bool) {
        if effect == .hmph { chipExit = .melt } else { chipExit = .pop }
        lastReaction = effect
        self.multiplier = multiplier
        hapticIntensity = RoundRules.hapticIntensity(multiplier: multiplier)
        if comboUp { comboUpCount += 1 }
        reactionCount += 1
    }

    /// Chip yang tampil setelah sinkron. SwiftUI memakai transisi dari render terakhir chip, jadi
    /// bila cara perginya (`chipExit`) baru diganti, chip lama ditahan satu sinkron lagi supaya
    /// pergi dengan transisi yang benar.
    static func commandAfterSync(current: Command?, next: Command?, exitJustChanged: Bool) -> Command? {
        guard exitJustChanged, let current, next != current else { return next }
        return current
    }
}
