//
//  CommandDeck.swift
//  AR2
//

import Foundation

/// Satu perintah hantu di ronde kilat.
struct Command: Equatable {
    let gesture: GhostGesture
    /// Jebakan: diucapkan tanpa "Ghost says", jadi pemain harus TIDAK melakukannya.
    let isTrap: Bool
    /// Waktu yang tersedia (detik).
    let duration: TimeInterval
}

/// Sumber perintah untuk `RoundEngine`. Tes memakai daftar perintah tetap.
protocol CommandSource {
    mutating func next(index: Int, ghostOnScreen: Bool) -> Command
}

/// RNG SplitMix64: urutan acak yang sama untuk benih yang sama (tes dan `-debug.roundSeed`).
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Membuat perintah berikutnya dari profil hantu: setengahnya gestur khas, sisanya dari kumpulan umum.
struct CommandDeck: CommandSource {
    private let challenge: GhostChallenge
    private let signature: [GhostGesture]
    private let shared: [GhostGesture]
    private var rng: SeededGenerator
    private var previous: Command?

    init(challenge: GhostChallenge, signature: [GhostGesture], faceCamera: Bool, seed: UInt64) {
        self.challenge = challenge
        self.signature = signature.map { $0.resolved(faceCamera: faceCamera) }
        self.shared = Self.sharedPool(faceCamera: faceCamera)
        self.rng = SeededGenerator(seed: seed)
    }

    /// Semua gestur kecuali `hideFace` dan `holdStill` (khusus gestur khas). Tanpa wajah: hanya tangan.
    static func sharedPool(faceCamera: Bool) -> [GhostGesture] {
        GhostGesture.allCases.filter { gesture in
            gesture != .hideFace && gesture != .holdStill && (faceCamera || !gesture.requiresFace)
        }
    }

    mutating func next(index: Int, ghostOnScreen: Bool) -> Command {
        let useSignature = Double.random(in: 0..<1, using: &rng) < RoundRules.signatureShare
        let gesture = pick(from: useSignature ? signature : shared, ghostOnScreen: ghostOnScreen)
            ?? pick(from: shared, ghostOnScreen: ghostOnScreen)
            ?? .smile

        let roll = Double.random(in: 0..<1, using: &rng)
        let isTrap = index >= RoundRules.trapFreeCommands
            && previous?.isTrap != true
            && gesture.isTrappable
            && roll < challenge.trapRate(at: index)

        let duration: TimeInterval = if isTrap {
            RoundRules.trapWindow
        } else if gesture == .holdStill {
            RoundRules.holdStillDuration + RoundRules.holdStillSlack
        } else {
            challenge.commandTime(at: index) * gesture.timeFactor
        }

        let command = Command(gesture: gesture, isTrap: isTrap, duration: duration)
        previous = command
        return command
    }

    private mutating func pick(from pool: [GhostGesture], ghostOnScreen: Bool) -> GhostGesture? {
        let allowed = pool.filter { gesture in
            (ghostOnScreen || gesture != .touchGhost)
                && !(previous.map { RoundRules.isForbidden($0.gesture, then: gesture) } ?? false)
        }
        return allowed.randomElement(using: &rng)
    }
}

/// Memilih titik tubuh berikutnya saat hantu pindah; tidak pernah titik yang sama.
struct SpotPicker {
    static let spots: [BodySpot] = [
        .aboveHead, .besideHead(.left), .besideHead(.right), .inFrontOfFace, .peekBehindHead,
        .shoulder(.left), .shoulder(.right), .chest, .palm,
    ]

    private var rng: SeededGenerator

    init(seed: UInt64) {
        rng = SeededGenerator(seed: seed)
    }

    mutating func next(after current: BodySpot) -> BodySpot {
        Self.spots.filter { $0 != current }.randomElement(using: &rng) ?? .aboveHead
    }
}
