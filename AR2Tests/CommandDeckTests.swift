//
//  CommandDeckTests.swift
//  AR2Tests
//

import Testing
@testable import AR2

struct CommandDeckTests {
    private func deck(_ ghost: Int = 0, face: Bool = true, seed: UInt64 = 7) -> CommandDeck {
        let g = GhostCatalog.all[ghost]
        return CommandDeck(challenge: g.challenge, signature: g.signatureGestures, faceCamera: face, seed: seed)
    }
    private func draw(_ d: inout CommandDeck, _ n: Int, onScreen: Bool = true) -> [Command] {
        (0..<n).map { d.next(index: $0, ghostOnScreen: onScreen) }
    }

    @Test func sameSeedSameCommands() {
        var a = deck(), b = deck()
        #expect(draw(&a, 50) == draw(&b, 50))
    }

    @Test func neverRepeatsOrFollowsAnImpliedGesture() {
        for seed in 0..<20 {
            var d = deck(1, seed: UInt64(seed))
            let gestures = draw(&d, 60).map(\.gesture)
            for (a, b) in zip(gestures, gestures.dropFirst()) {
                #expect(!RoundRules.isForbidden(a, then: b), "\(a) → \(b)")
            }
        }
    }

    @Test func trapsFollowTheirRules() {
        var d = deck(7) // Reaper: jebakan terbanyak
        let commands = draw(&d, 400)
        #expect(commands.prefix(5).allSatisfy { !$0.isTrap })
        for (a, b) in zip(commands, commands.dropFirst()) { #expect(!(a.isTrap && b.isTrap)) }
        #expect(commands.filter(\.isTrap).allSatisfy { $0.gesture.isTrappable && $0.duration == RoundRules.trapWindow })
        #expect(commands.contains { $0.isTrap })
    }

    @Test func worldModeHasNoFaceGestures() {
        var d = deck(1, face: false)
        #expect(draw(&d, 200).allSatisfy { !$0.gesture.requiresFace && $0.gesture != .hideFace })
    }

    @Test func noTouchWhenGhostOffScreen() {
        var d = deck(2) // Boo: touchGhost adalah gestur khas
        #expect(draw(&d, 200, onScreen: false).allSatisfy { $0.gesture != .touchGhost })
    }

    @Test func aboutHalfAreSignatureGestures() {
        var d = deck(0, seed: 99)
        let signature = Set(GhostCatalog.all[0].signatureGestures)
        let share = Double(draw(&d, 1000).filter { signature.contains($0.gesture) }.count) / 1000
        // 50% khas + sebagian kecil dari kumpulan umum yang juga memuat gestur khas
        #expect(share > 0.45 && share < 0.7)
    }

    @Test func durationsFollowTheCurve() {
        var d = deck(0)
        let first = d.next(index: 0, ghostOnScreen: true)
        let expected = first.gesture == .holdStill
            ? RoundRules.holdStillDuration + RoundRules.holdStillSlack
            : 5.0 * first.gesture.timeFactor
        #expect(abs(first.duration - expected) < 0.0001)
    }

    @Test func spotPickerNeverRepeats() {
        var picker = SpotPicker(seed: 3)
        var spot = BodySpot.aboveHead
        for _ in 0..<100 {
            let next = picker.next(after: spot)
            #expect(next != spot)
            spot = next
        }
    }
}
