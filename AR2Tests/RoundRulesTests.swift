//
//  RoundRulesTests.swift
//  AR2Tests
//

import Testing
@testable import AR2

struct RoundRulesTests {
    @Test func timeFactorsFollowTheSpec() {
        #expect(GhostGesture.smile.timeFactor == 1.0)
        #expect(GhostGesture.punch.timeFactor == 1.0)
        for slow in [GhostGesture.nod, .shakeHead, .wave, .touchGhost, .hideFace, .clap] {
            #expect(slow.timeFactor == 1.5, "\(slow)")
        }
    }

    @Test func holdStillAndHideFaceAreNeverTraps() {
        #expect(!GhostGesture.holdStill.isTrappable)
        #expect(!GhostGesture.hideFace.isTrappable)
        #expect(GhostGesture.smile.isTrappable)
    }

    @Test func impliedPairsAreForbiddenBothWays() {
        let pairs: [(GhostGesture, GhostGesture)] = [(.openPalm, .wave), (.fist, .punch), (.mouthOpen, .tongueOut), (.kiss, .cheekPuff)]
        for (a, b) in pairs {
            #expect(RoundRules.isForbidden(a, then: b))
            #expect(RoundRules.isForbidden(b, then: a))
        }
        #expect(RoundRules.isForbidden(.smile, then: .smile))
        #expect(!RoundRules.isForbidden(.smile, then: .wink))
    }

    @Test func multiplierGrowsEveryFourAndCapsAtFive() {
        #expect(RoundRules.multiplier(streak: 0) == 1)
        #expect(RoundRules.multiplier(streak: 3) == 1)
        #expect(RoundRules.multiplier(streak: 4) == 2)
        #expect(RoundRules.multiplier(streak: 16) == 5)
        #expect(RoundRules.multiplier(streak: 40) == 5)
    }

    @Test func starsFromScore() {
        #expect(RoundRules.stars(for: 1499) == 0)
        #expect(RoundRules.stars(for: 1500) == 1)
        #expect(RoundRules.stars(for: 4000) == 2)
        #expect(RoundRules.stars(for: 8000) == 3)
    }
}
