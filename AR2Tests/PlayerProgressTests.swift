//
//  PlayerProgressTests.swift
//  AR2Tests
//

import Testing
@testable import AR2

struct PlayerProgressTests {
    @Test func levelCurve() {
        #expect(PlayerProgress.level(forXP: 0) == 1)
        #expect(PlayerProgress.level(forXP: 299) == 1)
        #expect(PlayerProgress.level(forXP: 300) == 2)
        #expect(PlayerProgress.level(forXP: 749) == 2)
        #expect(PlayerProgress.level(forXP: 750) == 3)
        #expect(PlayerProgress.totalXP(forLevel: 30) == 69_600)
        #expect(PlayerProgress.level(forXP: 10_000_000) == 30)
    }

    @Test func progressWithinALevel() {
        #expect(PlayerProgress.progress(forXP: 400) == .init(level: 2, current: 100, needed: 450))
        #expect(PlayerProgress.progress(forXP: 999_999).isMax)
    }

    @Test func roundXPFollowsTheSpecExamples() {
        #expect(PlayerProgress.roundXP(score: 800, newStars: 0, newBest: false) == 130)
        #expect(PlayerProgress.roundXP(score: 5000, newStars: 2, newBest: true) == 800)
    }

    @Test func exactlyOneRewardPerLevel() {
        for level in 2...30 { #expect(CosmeticCatalog.reward(forLevel: level) != nil, "Lv \(level)") }
        #expect(CosmeticCatalog.reward(forLevel: 31) == nil)
        let ids = CosmeticCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        let rewards = CosmeticCatalog.all.filter { $0.level >= 2 }
        #expect(rewards.filter { $0.kind == .title }.count == 10)
        #expect(rewards.filter { $0.kind == .frame }.count == 10)
        #expect(rewards.filter { $0.kind == .aura }.count == 9)
    }

    @Test func rewardsAcrossSeveralLevelUps() {
        let gained = CosmeticCatalog.rewards(from: 1, to: 4)
        #expect(gained.map(\.level) == [2, 3, 4])
        #expect(gained.map(\.kind) == [.title, .frame, .aura])
    }
}
