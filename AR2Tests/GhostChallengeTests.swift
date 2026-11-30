//
//  GhostChallengeTests.swift
//  AR2Tests
//

import Testing
@testable import AR2

struct GhostChallengeTests {
    private let misterQ = GhostCatalog.all[0].challenge

    @Test func commandTimeShrinksToTheFloor() {
        #expect(misterQ.commandTime(at: 0) == 5.0)
        #expect(abs(misterQ.commandTime(at: 1) - 4.75) < 0.0001)
        #expect(misterQ.commandTime(at: 200) == RoundRules.floorTime)
    }

    @Test func trapRateRampsFromCommandFive() {
        #expect(misterQ.trapRate(at: 4) == 0)
        #expect(abs(misterQ.trapRate(at: 5) - 0.10) < 0.0001)
        #expect(abs(misterQ.trapRate(at: 10) - 0.125) < 0.0001)
        #expect(abs(misterQ.trapRate(at: 30) - 0.15) < 0.0001)
        let noTraps = GhostChallenge(startTime: 4, maxTrapRate: 0, relocateEvery: 3)
        #expect(noTraps.trapRate(at: 20) == 0)
    }

    @Test func relocationSpeedsUpAfterTwelve() {
        let nori = GhostCatalog.all[5].challenge
        #expect(nori.relocationInterval(afterCompleted: 12) == 2)
        #expect(nori.relocationInterval(afterCompleted: 13) == 1)
        #expect(misterQ.relocationInterval(afterCompleted: 13) == 3)
    }

    @Test func pixelIsTheFastestAndReaperTheTrickiest() {
        let all = GhostCatalog.all.map(\.challenge)
        #expect(all.map(\.startTime).min() == GhostCatalog.all[9].challenge.startTime)
        #expect(all.map(\.maxTrapRate).max() == GhostCatalog.all[7].challenge.maxTrapRate)
    }
}
