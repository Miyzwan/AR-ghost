//
//  TrackingGateTests.swift
//  AR2Tests
//

import Foundation
import Testing
@testable import AR2

struct TrackingGateTests {
    private func run(_ gate: inout TrackingGate, _ frames: [(Bool, GhostGesture?, TimeInterval)]) -> [TrackingGate.Action] {
        frames.map { gate.update(tracked: $0.0, expected: $0.1, at: $0.2) }.filter { $0 != .none }
    }

    @Test func briefLossDoesNotPause() {
        var g = TrackingGate()
        #expect(run(&g, [(true, .smile, 0), (false, .smile, 0.1), (false, .smile, 0.3), (true, .smile, 0.34)]).isEmpty)
    }

    @Test func pausesThenResumesAfterHalfASecond() {
        var g = TrackingGate()
        #expect(run(&g, [(true, .smile, 0), (false, .smile, 0.1), (false, .smile, 0.36)]) == [.pause])
        #expect(run(&g, [(true, .smile, 1.0), (true, .smile, 1.4)]).isEmpty)
        #expect(run(&g, [(true, .smile, 1.51)]) == [.resume])
    }

    @Test func hideFaceNeverPauses() {
        var g = TrackingGate()
        #expect(run(&g, [(true, .hideFace, 0), (false, .hideFace, 0.1), (false, .hideFace, 3)]).isEmpty)
    }

    @Test func graceAfterHideFace() {
        var g = TrackingGate()
        _ = run(&g, [(false, .hideFace, 0), (false, .hideFace, 1)])
        #expect(run(&g, [(false, .smile, 1.5), (false, .smile, 1.9)]).isEmpty)
        #expect(run(&g, [(false, .smile, 2.3)]) == [.pause])
    }
}
