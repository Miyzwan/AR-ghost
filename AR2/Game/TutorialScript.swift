//
//  TutorialScript.swift
//  AR2
//

import Foundation

/// Tutorial sekali jalan sebelum ronde pertama: tiga perintah latihan tanpa batas waktu, lalu satu
/// jebakan latihan. Tertipu jebakan tidak mengurangi nyawa; jebakan diulang sampai dibiarkan lewat.
struct TutorialScript {
    enum Event: Equatable {
        case advanced, fooled, finished
    }

    static let trapWindow: TimeInterval = 3

    private static let practice: [GhostGesture] = [.smile, .nod, .openPalm]
    private static let trapGesture: GhostGesture = .smile

    private let faceCamera: Bool
    /// 0–2 latihan, 3 jebakan, 4 selesai.
    private(set) var stepIndex = 0
    private var trapStart: TimeInterval
    private var wasFooled = false

    init(faceCamera: Bool, startTime: TimeInterval) {
        self.faceCamera = faceCamera
        trapStart = startTime
    }

    var isTrap: Bool { stepIndex == Self.practice.count }
    var isFinished: Bool { stepIndex > Self.practice.count }

    var expectedGesture: GhostGesture? {
        if stepIndex < Self.practice.count { return Self.practice[stepIndex].resolved(faceCamera: faceCamera) }
        return isTrap ? Self.trapGesture.resolved(faceCamera: faceCamera) : nil
    }

    var line: LocalizedStringResource {
        switch stepIndex {
        case 0: "Do what the ghost says, before time runs out!"
        case 1: "Nice! Real orders start with “Ghost says”."
        case 2: "One more. You're a natural!"
        case 3: wasFooled ? "Gotcha! Only obey when the ghost says so." : "No “Ghost says”? Then DON'T do it!"
        default: "You're ready. Let's play for real!"
        }
    }

    mutating func gestureCompleted(at now: TimeInterval) -> Event? {
        if stepIndex < Self.practice.count {
            stepIndex += 1
            trapStart = now
            return .advanced
        }
        guard isTrap else { return nil }
        wasFooled = true
        trapStart = now
        return .fooled
    }

    /// Jebakan lolos bila dibiarkan selama `trapWindow`.
    mutating func update(at now: TimeInterval) -> Event? {
        guard isTrap, now - trapStart >= Self.trapWindow else { return nil }
        stepIndex += 1
        return .finished
    }
}
