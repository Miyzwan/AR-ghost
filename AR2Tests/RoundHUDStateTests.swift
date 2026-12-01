//
//  RoundHUDStateTests.swift
//  AR2Tests
//

import Testing
@testable import AR2

struct RoundHUDStateTests {
    @Test func recordReactionPublishesTheNewMultiplier() {
        var hud = RoundHUDState(isActive: true)
        hud.multiplier = 1
        hud.recordReaction(.love, multiplier: 2, comboUp: true)
        // Banner kombo membaca pengali ini di render berikutnya, sebelum syncHUD
        #expect(hud.multiplier == 2)
        #expect(hud.comboUpCount == 1)
        #expect(hud.reactionCount == 1)
        #expect(hud.lastReaction == .love)
        #expect(hud.chipExit == .pop)
        #expect(abs(hud.hapticIntensity - 0.7) < 0.0001)
    }

    @Test func passedTrapMeltsTheChip() {
        var hud = RoundHUDState(isActive: true)
        hud.recordReaction(.hmph, multiplier: 1, comboUp: false)
        #expect(hud.chipExit == .melt)
        #expect(hud.comboUpCount == 0)
    }

    @Test func chipStaysOneSyncWhenItsExitJustChanged() {
        let old = Command(gesture: .smile, isTrap: false, duration: 4)
        let new = Command(gesture: .nod, isTrap: false, duration: 4)
        // Exit baru saja diganti: chip lama ditahan satu sinkron supaya transisi memakai exit baru
        #expect(RoundHUDState.commandAfterSync(current: old, next: nil, exitJustChanged: true) == old)
        #expect(RoundHUDState.commandAfterSync(current: old, next: new, exitJustChanged: true) == old)
        #expect(RoundHUDState.commandAfterSync(current: old, next: nil, exitJustChanged: false) == nil)
        #expect(RoundHUDState.commandAfterSync(current: nil, next: new, exitJustChanged: true) == new)
        #expect(RoundHUDState.commandAfterSync(current: old, next: old, exitJustChanged: true) == old)
    }
}
