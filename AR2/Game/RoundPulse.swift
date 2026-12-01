//
//  RoundPulse.swift
//  AR2
//

import Foundation

/// Satu ketukan irama ronde.
struct PulseBeat: Equatable {
    enum Kind: Equatable {
        /// Dentum rendah di awal tiap bar.
        case base
        /// Ketukan tinggi di tengah bar saat kombo ≥ x3.
        case high
        /// Detak jantung "dug-dug" pengganti dentum saat nyawa tinggal satu.
        case heart
    }

    let kind: Kind
    let volume: Float
    let at: TimeInterval

    /// Nama `.wav` di `AR2/Assets/Sounds`.
    var sound: String {
        switch kind {
        case .base: "fx_beat"
        case .high: "fx_beat_hi"
        case .heart: "fx_heart"
        }
    }
}

/// Aturan irama ronde. Pengganti lagu latar selama bermain: makin rapat saat waktu menipis,
/// makin ramai saat kombo naik, dan berdetak seperti jantung saat nyawa tinggal satu.
enum RoundPulse {
    /// Jarak antar-bar: 0,6 dtk saat perintah baru, 0,3 dtk saat waktunya hampir habis.
    /// `nil` (hantu pindah, tutorial) berarti tempo tenang 0,6 dtk.
    static func interval(timeFraction: Double?) -> TimeInterval {
        guard let timeFraction else { return 0.6 }
        return 0.3 + 0.3 * min(max(timeFraction, 0), 1)
    }

    /// Irama hanya berbunyi selama permainan berjalan; intro, hitung mundur, jeda, dan akhir sunyi.
    static func isAudible(_ phase: RoundEngine.Phase) -> Bool {
        switch phase {
        case .command, .reacting, .moving: true
        case .intro, .countdown, .paused, .over: false
        }
    }
}

/// Penjadwal ketukan berbasis timestamp, dipanggil tiap frame. Tanpa timer.
struct PulseScheduler {
    static let heartGap: TimeInterval = 0.12
    /// Toleransi pembulatan saat membandingkan waktu.
    private static let epsilon: TimeInterval = 1e-6

    private var nextBarAt: TimeInterval?
    private var pending: [PulseBeat] = []

    /// Ketukan yang jatuh tempo sampai `now`, urut waktu.
    mutating func due(at now: TimeInterval, audible: Bool, timeFraction: Double?, multiplier: Int, hearts: Int) -> [PulseBeat] {
        guard audible else {
            nextBarAt = nil
            pending.removeAll()
            return []
        }

        let interval = RoundPulse.interval(timeFraction: timeFraction)
        var barAt = nextBarAt ?? now
        // Frame tersendat atau aplikasi kembali aktif: jangan susul bar yang terlewat
        if barAt < now - interval {
            pending.removeAll()
            barAt = now
        }
        while barAt <= now + Self.epsilon {
            pending += Self.bar(at: barAt, interval: interval, multiplier: multiplier, hearts: hearts)
            barAt += interval
        }
        nextBarAt = barAt

        pending.sort { $0.at < $1.at }
        let ready = pending.filter { $0.at <= now + Self.epsilon }
        pending.removeAll { $0.at <= now + Self.epsilon }
        return ready
    }

    private static func bar(at time: TimeInterval, interval: TimeInterval, multiplier: Int, hearts: Int) -> [PulseBeat] {
        var beats: [PulseBeat]
        if hearts == 1 {
            beats = [PulseBeat(kind: .heart, volume: 0.75, at: time), PulseBeat(kind: .heart, volume: 0.75, at: time + heartGap)]
        } else {
            beats = [PulseBeat(kind: .base, volume: multiplier >= 5 ? 0.85 : 0.7, at: time)]
        }
        if multiplier >= 3 {
            beats.append(PulseBeat(kind: .high, volume: 0.5, at: time + interval / 2))
        }
        return beats
    }
}
