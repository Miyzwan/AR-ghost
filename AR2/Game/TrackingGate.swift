//
//  TrackingGate.swift
//  AR2
//

import Foundation

/// Memutuskan kapan ronde dijeda karena wajah (atau bidang) hilang dari kamera, dan kapan dilanjutkan.
/// Perintah "tutup wajah" sengaja membuat wajah hilang, jadi saat itu (dan sebentar sesudahnya) diabaikan.
struct TrackingGate {
    enum Action: Equatable {
        case none, pause, resume
    }

    /// Hilang lebih lama dari ini → jeda.
    static let lostAfter: TimeInterval = 0.25
    /// Terlacak lagi selama ini → lanjut.
    static let regainAfter: TimeInterval = 0.5
    /// Masa abaikan setelah perintah `hideFace` terakhir.
    static let hideFaceGrace: TimeInterval = 1.0

    private(set) var isPaused = false
    private var lostSince: TimeInterval?
    private var regainedSince: TimeInterval?
    private var lastHideFace: TimeInterval?

    mutating func update(tracked: Bool, expected: GhostGesture?, at now: TimeInterval) -> Action {
        if expected == .hideFace { lastHideFace = now }

        if tracked {
            lostSince = nil
        } else if lostSince == nil {
            lostSince = now
        }

        if isPaused {
            guard tracked else {
                regainedSince = nil
                return .none
            }
            let since = regainedSince ?? now
            regainedSince = since
            guard now - since >= Self.regainAfter else { return .none }
            isPaused = false
            regainedSince = nil
            return .resume
        }

        guard let lostSince else { return .none }
        // Hitungan "hilang" baru dimulai setelah masa abaikan `hideFace` habis
        let graceEnd = lastHideFace.map { $0 + Self.hideFaceGrace } ?? -.infinity
        guard now >= graceEnd, now - max(lostSince, graceEnd) > Self.lostAfter else { return .none }
        isPaused = true
        regainedSince = nil
        return .pause
    }
}
