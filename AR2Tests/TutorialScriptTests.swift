//
//  TutorialScriptTests.swift
//  AR2Tests
//

import Foundation
import Testing
@testable import AR2

struct TutorialScriptTests {
    @Test func practiceThenTrapThenDone() {
        var t = TutorialScript(faceCamera: true, startTime: 0)
        #expect(t.expectedGesture == .smile && !t.isTrap)
        #expect(t.update(at: 100) == nil) // latihan tanpa batas waktu
        #expect(t.gestureCompleted(at: 100) == .advanced)
        #expect(t.gestureCompleted(at: 101) == .advanced)
        #expect(t.gestureCompleted(at: 102) == .advanced)
        #expect(t.isTrap && t.expectedGesture == .smile)
        #expect(t.update(at: 105.1) == .finished)
        #expect(t.expectedGesture == nil)
    }

    @Test func fooledTrapRestartsWithoutPenalty() {
        var t = TutorialScript(faceCamera: true, startTime: 0)
        for s in 0..<3 { _ = t.gestureCompleted(at: Double(s)) }
        #expect(t.gestureCompleted(at: 3) == .fooled)
        #expect(t.isTrap)
        #expect(t.update(at: 5.9) == nil)
        #expect(t.update(at: 6.01) == .finished)
    }

    @Test func worldModeUsesHandGestures() {
        let t = TutorialScript(faceCamera: false, startTime: 0)
        #expect(t.expectedGesture == .thumbsUp)
    }

    @Test func linesFitTheBubble() {
        var t = TutorialScript(faceCamera: true, startTime: 0)
        var lines = [String(localized: t.line)]
        for s in 0..<3 { _ = t.gestureCompleted(at: Double(s)); lines.append(String(localized: t.line)) }
        _ = t.gestureCompleted(at: 3); lines.append(String(localized: t.line))
        _ = t.update(at: 7); lines.append(String(localized: t.line))
        #expect(Set(lines).count == 6)
        #expect(lines.allSatisfy { $0.count <= 72 })
    }
}
