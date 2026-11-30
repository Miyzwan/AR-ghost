//
//  FaceGestureDetectorTests.swift
//  AR2Tests
//

import Foundation
import Testing
@testable import AR2

struct FaceGestureDetectorTests {
    private let fps: TimeInterval = 1.0 / 30

    /// Memutar deret sinyal per frame dan mengembalikan waktu pertama gestur selesai.
    private func run(
        _ expected: GhostGesture, frames: Int, handsVisible: Bool = false,
        signals: (TimeInterval) -> FaceSignals?
    ) -> TimeInterval? {
        var detector = FaceGestureDetector()
        // Satu frame netral dulu: gestur tahan baru dihitung setelah terlihat tidak cocok sekali
        if ![.holdStill, .nod, .shakeHead].contains(expected) {
            _ = detector.process(FaceSignals(), handsVisible: handsVisible, expected: expected, at: -fps)
        }
        for i in 0..<frames {
            let t = Double(i) * fps
            if detector.process(signals(t), handsVisible: handsVisible, expected: expected, at: t).didComplete {
                return t
            }
        }
        return nil
    }

    @Test func heldSmileCompletes() {
        let done = run(.smile, frames: 60) { _ in FaceSignals(smile: 0.8) }
        #expect(done != nil)
        #expect((done ?? 0) >= FaceGestureDetector.expressionHold - 0.001)
    }

    @Test func flashOfSmileDoesNotComplete() {
        let done = run(.smile, frames: 60) { t in FaceSignals(smile: t < 0.2 ? 0.8 : 0.1) }
        #expect(done == nil)
    }

    @Test func blinkingBothEyesIsNotAWink() {
        let both = run(.wink, frames: 30) { _ in FaceSignals(blinkLeft: 0.9, blinkRight: 0.9) }
        #expect(both == nil)
        let one = run(.wink, frames: 30) { _ in FaceSignals(blinkLeft: 0.9, blinkRight: 0.1) }
        #expect(one != nil)
    }

    @Test func nodNeedsDownUpDown() {
        // Menunduk-mendongak 20° dua kali per detik
        let nod = run(.nod, frames: 60) { t in FaceSignals(pitch: Float(0.35 * sin(t * 2 * .pi * 2))) }
        #expect(nod != nil)

        // Menoleh tidak dihitung sebagai angguk
        let turn = run(.nod, frames: 60) { t in FaceSignals(yaw: Float(0.35 * sin(t * 2 * .pi * 2))) }
        #expect(turn == nil)
    }

    @Test func shakeReadsYaw() {
        let shake = run(.shakeHead, frames: 60) { t in FaceSignals(yaw: Float(0.35 * sin(t * 2 * .pi * 2))) }
        #expect(shake != nil)
    }

    @Test func holdStillNeedsQuietHeadAndNoHands() {
        let still = run(.holdStill, frames: 120) { _ in FaceSignals() }
        #expect(still != nil)
        #expect((still ?? 0) >= FaceGestureDetector.stillDuration - 0.001)

        let withHands = run(.holdStill, frames: 120, handsVisible: true) { _ in FaceSignals() }
        #expect(withHands == nil)

        let moving = run(.holdStill, frames: 120) { t in FaceSignals(yaw: Float(0.3 * sin(t * 2 * .pi))) }
        #expect(moving == nil)
    }

    @Test func holdStillWorksWithoutFaceInWorldMode() {
        let done = run(.holdStill, frames: 120) { _ in nil }
        #expect(done != nil)
    }

    @Test func handGesturesAreIgnored() {
        let done = run(.openPalm, frames: 60) { _ in FaceSignals(smile: 1, jawOpen: 1) }
        #expect(done == nil)
    }

    /// Senyum yang masih ditahan dari perintah sebelumnya tidak boleh langsung selesai.
    @Test func smileAlreadyHeldNeedsRelease() {
        var detector = FaceGestureDetector()
        var t: TimeInterval = 0
        while t <= 1.0 {
            #expect(!detector.process(FaceSignals(smile: 0.9), handsVisible: false, expected: .smile, at: t).didComplete)
            t += fps
        }
        _ = detector.process(FaceSignals(smile: 0), handsVisible: false, expected: .smile, at: 1.05)
        var done = false
        t = 1.1
        while t <= 1.65 {
            done = done || detector.process(FaceSignals(smile: 0.9), handsVisible: false, expected: .smile, at: t).didComplete
            t += fps
        }
        #expect(done)
    }

    @Test func holdStillUsesConfiguredDuration() {
        var detector = FaceGestureDetector()
        detector.stillDuration = 1.5
        var doneAt: TimeInterval?
        for i in 0..<90 {
            let t = Double(i) * fps
            if detector.process(FaceSignals(), handsVisible: false, expected: .holdStill, at: t).didComplete, doneAt == nil {
                doneAt = t
            }
        }
        #expect(doneAt != nil)
        #expect((doneAt ?? 0) > 1.4 && (doneAt ?? 0) < 1.6)
    }

    /// Ronde kilat memakai durasi diam yang lebih singkat (perintah hanya 3,5 dtk).
    @Test func defaultStillDurationMatchesTheRound() {
        #expect(FaceGestureDetector().stillDuration == RoundRules.holdStillDuration)
    }

    /// Setelah reset (perintah non-wajah di antaranya), gestur yang sama harus dilepas dulu lagi.
    @Test func resetRequiresFreshOnsetAgain() {
        var detector = FaceGestureDetector()
        _ = detector.process(FaceSignals(), handsVisible: false, expected: .smile, at: 0)
        var done = false
        var t = 0.05
        while t <= 0.7 {
            done = done || detector.process(FaceSignals(smile: 0.9), handsVisible: false, expected: .smile, at: t).didComplete
            t += fps
        }
        #expect(done)
        detector.reset()
        var again = false
        t = 1.0
        while t <= 2.0 {
            again = again || detector.process(FaceSignals(smile: 0.9), handsVisible: false, expected: .smile, at: t).didComplete
            t += fps
        }
        #expect(!again)
    }
}
