//
//  RoundRules.swift
//  AR2
//

import Foundation

/// Angka-angka aturan ronde kilat (lihat spesifikasi §5). Semua bisa disetel setelah uji main.
enum RoundRules {
    static let hearts = 3
    static let commandsToWin = 25

    /// Waktu perintah dikali `decay` tiap perintah, tapi tidak pernah di bawah `floorTime`.
    static let decay = 0.95
    static let floorTime: TimeInterval = 1.6

    static let trapWindow: TimeInterval = 1.6
    /// Tidak ada jebakan di perintah-perintah pertama.
    static let trapFreeCommands = 5
    /// Peluang jebakan naik linear sampai perintah ini.
    static let trapRampEnd = 15
    static let trapStartRate = 0.10

    /// `holdStill` di ronde lebih singkat daripada di cerita lama.
    static let holdStillDuration: TimeInterval = 1.5
    static let holdStillSlack: TimeInterval = 2.0

    static let reactDuration: TimeInterval = 0.35
    static let missDuration: TimeInterval = 0.6
    static let introDuration: TimeInterval = 2.5
    static let countdownDuration: TimeInterval = 3.0

    static let winBonus = 1000
    static let basePoints = 100
    static let speedBonus = 100
    static let trapPoints = 50
    static let maxMultiplier = 5
    static let streakPerMultiplier = 4

    /// Skor minimum untuk ★, ★★, ★★★.
    static let starThresholds = [1500, 4000, 8000]

    /// Setelah perintah ke sekian, hantu pindah lebih sering.
    static let relocateSpeedupAfter = 12
    /// Porsi perintah yang diambil dari gestur khas hantu.
    static let signatureShare = 0.5

    /// Pasangan gestur yang saling "menyiratkan": yang kedua bisa selesai karena sisa gestur pertama.
    private static let impliedPairs: [(GhostGesture, GhostGesture)] = [
        (.openPalm, .wave), (.fist, .punch), (.mouthOpen, .tongueOut), (.kiss, .cheekPuff),
    ]

    /// Gestur yang sama atau pasangan tersirat tidak boleh berurutan.
    static func isForbidden(_ previous: GhostGesture, then next: GhostGesture) -> Bool {
        previous == next || impliedPairs.contains { ($0.0 == previous && $0.1 == next) || ($0.1 == previous && $0.0 == next) }
    }

    static func multiplier(streak: Int) -> Int {
        min(1 + max(streak, 0) / streakPerMultiplier, maxMultiplier)
    }

    /// Kecepatan (dan nada) suara sorak dan efek: naik 5% per streak, paling tinggi 1,35×.
    static func comboPitch(streak: Int) -> Float {
        min(1 + 0.05 * Float(max(streak, 0)), 1.35)
    }

    /// Kekuatan getaran efek: makin kuat mengikuti pengali kombo.
    static func hapticIntensity(multiplier: Int) -> Double {
        min(0.6 + 0.1 * Double(max(multiplier, 1) - 1), 1.0)
    }

    static func stars(for score: Int) -> Int {
        starThresholds.filter { score >= $0 }.count
    }
}

extension GhostGesture {
    /// Pengali waktu perintah: gestur yang butuh gerakan berulang diberi waktu lebih.
    var timeFactor: Double {
        switch self {
        case .nod, .shakeHead, .wave, .touchGhost, .hideFace, .clap: 1.5
        default: 1.0
        }
    }

    /// `holdStill` berarti "tidak melakukan apa-apa", jadi tidak masuk akal sebagai jebakan;
    /// `hideFace` membuat wajah hilang dari kamera.
    var isTrappable: Bool {
        self != .holdStill && self != .hideFace
    }
}
