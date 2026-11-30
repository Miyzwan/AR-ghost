//
//  RoundEngineTests.swift
//  AR2Tests
//

import Foundation
import Testing
@testable import AR2

private struct Scripted: CommandSource {
    var commands: [Command]
    mutating func next(index: Int, ghostOnScreen: Bool) -> Command { commands[index % commands.count] }
}
private let smile = Command(gesture: .smile, isTrap: false, duration: 4)
private let trap = Command(gesture: .wink, isTrap: true, duration: 1.6)
private let calm = GhostChallenge(startTime: 4, maxTrapRate: 0, relocateEvery: 100)

struct RoundEngineTests {
    /// Mesin yang sudah berada di perintah pertama pada t = 3.
    private func started(_ cmds: [Command] = [smile], challenge: GhostChallenge = calm, noMiss: Bool = false) -> RoundEngine {
        var e = RoundEngine(challenge: challenge, commands: Scripted(commands: cmds), skipIntro: true, noMiss: noMiss, startTime: 0)
        _ = e.update(at: 0, ghostOnScreen: true)
        _ = e.update(at: 3, ghostOnScreen: true)
        return e
    }
    /// Menyelesaikan reaksi lalu masuk ke perintah berikutnya.
    private func nextCommand(_ e: inout RoundEngine, at t: TimeInterval) { _ = e.update(at: t, ghostOnScreen: true) }

    @Test func introThenCountdownThenFirstCommand() {
        var e = RoundEngine(challenge: calm, commands: Scripted(commands: [smile]), skipIntro: false, startTime: 0)
        #expect(e.update(at: 1, ghostOnScreen: true).isEmpty)
        #expect(e.update(at: 2.5, ghostOnScreen: true) == [.countdownStarted])
        #expect(e.countdownRemaining(at: 2.6) == 3)
        #expect(e.update(at: 5.5, ghostOnScreen: true) == [.commandStarted(smile)])
    }

    @Test func instantSuccessScoresTwoHundred() {
        var e = started()
        #expect(e.gestureCompleted(at: 3) == [.success(points: 200)])
        #expect(e.score == 200 && e.streak == 1 && e.completed == 1)
        #expect(e.phase == .reacting(until: 3.35))
    }

    @Test func multiplierAppliesFromTheFifthSuccess() {
        var e = started()
        var t: TimeInterval = 3
        for _ in 0..<4 { _ = e.gestureCompleted(at: t); t += 0.35; nextCommand(&e, at: t) }
        #expect(e.gestureCompleted(at: t) == [.success(points: 400)])
    }

    @Test func timeoutCostsAHeartAndTheStreak() {
        var e = started()
        _ = e.gestureCompleted(at: 3); nextCommand(&e, at: 3.35)
        #expect(e.update(at: 3.35 + 4.01, ghostOnScreen: true) == [.miss(.timeout)])
        #expect(e.hearts == 2 && e.streak == 0 && e.completed == 2)
    }

    @Test func ignoredTrapPassesAndDoneTrapFools() {
        var e = started([trap])
        #expect(e.update(at: 4.61, ghostOnScreen: true) == [.trapPassed(points: 50)])
        var f = started([trap])
        #expect(f.gestureCompleted(at: 3.5) == [.miss(.fooledByTrap)])
        #expect(f.hearts == 2)
    }

    @Test func threeMissesLose() {
        var e = started()
        var t: TimeInterval = 3
        var events: [RoundEvent] = []
        for _ in 0..<3 { t += 4.01; events += e.update(at: t, ghostOnScreen: true); t += 0.6; events += e.update(at: t, ghostOnScreen: true) }
        #expect(events.contains(.finished(.lost)))
        #expect(e.phase == .over(.lost))
        #expect(e.update(at: t + 10, ghostOnScreen: true).isEmpty)
    }

    @Test func twentyFifthCommandWinsWithBonus() {
        var e = started()
        var t: TimeInterval = 3
        var last: [RoundEvent] = []
        for _ in 0..<25 { last = e.gestureCompleted(at: t); t += 0.35; nextCommand(&e, at: t) }
        #expect(last.contains(.finished(.won)))
        #expect(e.score > 1000 && e.phase == .over(.won))
    }

    @Test func lastCommandMissOnLastHeartLoses() {
        var e = started()
        var t: TimeInterval = 3
        for _ in 0..<22 { _ = e.gestureCompleted(at: t); t += 0.35; nextCommand(&e, at: t) }
        for _ in 0..<2 { t += 4.01; _ = e.update(at: t, ghostOnScreen: true); t += 0.6; nextCommand(&e, at: t) }
        #expect(e.completed == 24 && e.hearts == 1)
        let events = e.update(at: t + 4.01, ghostOnScreen: true)
        #expect(events.contains(.finished(.lost)))
        #expect(!events.contains(.finished(.won)))
    }

    @Test func relocatesOnScheduleAndWaitsForArrival() {
        var e = started(challenge: GhostChallenge(startTime: 4, maxTrapRate: 0, relocateEvery: 2))
        _ = e.gestureCompleted(at: 3); nextCommand(&e, at: 3.35)
        _ = e.gestureCompleted(at: 3.5)
        #expect(e.update(at: 3.85, ghostOnScreen: true) == [.relocate])
        #expect(e.phase == .moving)
        #expect(e.update(at: 9, ghostOnScreen: true).isEmpty)
        #expect(e.arrived(at: 9, ghostOnScreen: true) == [.commandStarted(smile)])
    }

    @Test func pauseDuringCommandRestartsItWithFullTime() {
        var e = started()
        e.pause(at: 5)
        #expect(e.update(at: 20, ghostOnScreen: true).isEmpty)
        #expect(e.resume(at: 20, countdown: false) == [.commandStarted(smile)])
        #expect(e.timeRemaining(at: 20) == 1)
        #expect(e.hearts == 3)
    }

    @Test func resumeWithCountdownRepeatsTheSameCommand() {
        var e = started([smile, trap])
        e.pause(at: 4)
        #expect(e.resume(at: 10, countdown: true) == [.countdownStarted])
        #expect(e.update(at: 13, ghostOnScreen: true) == [.commandStarted(smile)])
    }

    @Test func pauseDuringReactingShiftsTime() {
        var e = started()
        _ = e.gestureCompleted(at: 3)
        e.pause(at: 3.1)
        _ = e.resume(at: 10, countdown: false)
        #expect(e.update(at: 10.2, ghostOnScreen: true).isEmpty)
        #expect(e.update(at: 10.26, ghostOnScreen: true) == [.commandStarted(smile)])
    }

    @Test func gestureOutsideACommandIsIgnored() {
        var e = started()
        _ = e.gestureCompleted(at: 3)
        #expect(e.gestureCompleted(at: 3.1).isEmpty)
    }

    @Test func noMissKeepsHearts() {
        var e = started(noMiss: true)
        _ = e.update(at: 7.01, ghostOnScreen: true)
        #expect(e.hearts == 3)
    }
}
