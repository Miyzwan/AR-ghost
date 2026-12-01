//
//  ProgressRulesTests.swift
//  AR2Tests
//

import Testing
@testable import AR2

struct ProgressRulesTests {
    private let ids = GhostCatalog.all.map(\.id)

    @Test func firstGhostOnlyAtTheStart() {
        let p = SavedProgress(records: [:], xp: 0)
        #expect(ProgressRules.isUnlocked(index: 0, ids: ids, progress: p, legacyCompleted: []))
        #expect(!ProgressRules.isUnlocked(index: 1, ids: ids, progress: p, legacyCompleted: []))
    }

    @Test func aStarOrALevelUnlocksTheNext() {
        let star = SavedProgress(records: [ids[0]: GhostRecord(best: 1600, stars: 1)], xp: 0)
        #expect(ProgressRules.isUnlocked(index: 1, ids: ids, progress: star, legacyCompleted: []))
        let lv3 = SavedProgress(records: [:], xp: 750)
        #expect(ProgressRules.isUnlocked(index: 1, ids: ids, progress: lv3, legacyCompleted: []))
        #expect(!ProgressRules.isUnlocked(index: 2, ids: ids, progress: lv3, legacyCompleted: []))
    }

    @Test func legacyStoriesStayUnlocked() {
        let p = SavedProgress(records: [:], xp: 0)
        #expect(ProgressRules.isUnlocked(index: 4, ids: ids, progress: p, legacyCompleted: [ids[3]]))
    }

    @Test func finishRoundUpdatesRecordsXPAndUnlocks() {
        var p = SavedProgress(records: [:], xp: 0)
        let s = ProgressRules.finishRound(ghostID: ids[0], score: 4200, outcome: .lost, ids: ids, progress: &p, legacyCompleted: [])
        #expect(s.stars == 2 && s.newStars == 2 && s.isNewBest)
        #expect(s.xpGained == 50 + 420 + 200 + 50)
        #expect(s.levelBefore == 1 && s.levelAfter == 2)
        #expect(s.rewards.map(\.level) == [2])
        #expect(s.newlyUnlocked == [ids[1]])
        #expect(p.records[ids[0]] == GhostRecord(best: 4200, stars: 2))
    }

    @Test func worseScoreKeepsTheRecord() {
        var p = SavedProgress(records: [ids[0]: GhostRecord(best: 5000, stars: 2)], xp: 0)
        let s = ProgressRules.finishRound(ghostID: ids[0], score: 900, outcome: .lost, ids: ids, progress: &p, legacyCompleted: [])
        #expect(!s.isNewBest && s.newStars == 0)
        #expect(p.records[ids[0]] == GhostRecord(best: 5000, stars: 2))
        #expect(s.xpGained == 140)
    }

    @Test func migrationRunsOnce() {
        var p = SavedProgress(records: [:], xp: 0)
        #expect(ProgressRules.migrateLegacy(&p, legacyCompleted: [ids[0], ids[1]], alreadyMigrated: false))
        #expect(p.xp == 300)
        #expect(!ProgressRules.migrateLegacy(&p, legacyCompleted: [ids[0], ids[1]], alreadyMigrated: true))
        #expect(p.xp == 300)
    }

    @Test func recordsSurviveEncoding() {
        let p = SavedProgress(records: [ids[2]: GhostRecord(best: 10, stars: 0)], xp: 5)
        #expect(SavedProgress.decodeRecords(p.encodedRecords()) == p.records)
        #expect(SavedProgress.decodeRecords("not json").isEmpty)
    }

    @Test func decodingFollowsTheLatestText() {
        let first = SavedProgress(records: [ids[0]: GhostRecord(best: 3, stars: 1)], xp: 0).encodedRecords()
        let second = SavedProgress(records: [ids[1]: GhostRecord(best: 9, stars: 2)], xp: 0).encodedRecords()
        #expect(SavedProgress.decodeRecords(first)[ids[0]]?.best == 3)
        #expect(SavedProgress.decodeRecords(first)[ids[0]]?.best == 3)
        #expect(SavedProgress.decodeRecords(second)[ids[0]] == nil)
        #expect(SavedProgress.decodeRecords(second)[ids[1]]?.stars == 2)
        #expect(SavedProgress.decodeRecords("").isEmpty)
    }
}
