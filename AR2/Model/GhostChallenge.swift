//
//  GhostChallenge.swift
//  AR2
//

import Foundation

/// Rasa ronde kilat satu hantu: seberapa cepat, seberapa sering menjebak, dan seberapa sering pindah.
struct GhostChallenge: Equatable {
    /// Waktu perintah pertama (detik), sebelum dikali `GhostGesture.timeFactor`.
    let startTime: TimeInterval
    /// Peluang jebakan tertinggi, dicapai di perintah ke-`RoundRules.trapRampEnd`.
    let maxTrapRate: Double
    /// Hantu pindah titik tiap sekian perintah selesai.
    let relocateEvery: Int

    func commandTime(at index: Int) -> TimeInterval {
        max(RoundRules.floorTime, startTime * pow(RoundRules.decay, Double(max(index, 0))))
    }

    func trapRate(at index: Int) -> Double {
        guard index >= RoundRules.trapFreeCommands else { return 0 }
        let start = min(RoundRules.trapStartRate, maxTrapRate)
        let span = Double(RoundRules.trapRampEnd - RoundRules.trapFreeCommands)
        let t = min(Double(index - RoundRules.trapFreeCommands) / span, 1)
        return start + (maxTrapRate - start) * t
    }

    func relocationInterval(afterCompleted count: Int) -> Int {
        count > RoundRules.relocateSpeedupAfter ? max(1, relocateEvery - 1) : relocateEvery
    }
}
