//
//  ReactionEffectTests.swift
//  AR2Tests
//

import Foundation
import simd
import Testing
@testable import AR2

struct ReactionEffectTests {
    private func isNeutral(_ result: (pose: StylePose, stretch: Float)) -> Bool {
        simd_length(result.pose.offset) < 0.001
            && abs(result.pose.scale - 1) < 0.001
            && abs(result.stretch - 1) < 0.001
            && simd_length(result.pose.rotation.act([1, 0, 0]) - [1, 0, 0]) < 0.01
            && simd_length(result.pose.rotation.act([0, 1, 0]) - [0, 1, 0]) < 0.01
    }

    @Test func everyGestureHasAReaction() {
        let expected: [GhostGesture: ReactionEffect] = [
            .cheekPuff: .blow, .wave: .blow,
            .smile: .love, .kiss: .love,
            .mouthOpen: .scare, .eyebrowRaise: .scare, .tongueOut: .scare,
            .shakeHead: .dizzy, .tiltHead: .dizzy, .hideFace: .dizzy,
            .nod: .bonk, .fist: .bonk,
            .point: .tickle, .pinch: .tickle, .touchGhost: .tickle,
            .wink: .pose, .peace: .pose, .thumbsUp: .pose, .clap: .pose,
            .openPalm: .highFive,
            .punch: .punch,
            .holdStill: .freeze,
        ]
        #expect(expected.count == GhostGesture.allCases.count)
        for gesture in GhostGesture.allCases {
            #expect(gesture.reaction == expected[gesture], "\(gesture)")
            #expect(gesture.reaction != .hmph)
        }
    }

    @Test func durationsFitTheTempo() {
        for effect in ReactionEffect.allCases where effect != .punch {
            #expect(effect.duration > ReactionEffect.hitStop, "\(effect)")
            #expect(effect.duration <= 0.45, "\(effect)")
        }
        #expect(ReactionEffect.punch.duration == 0)
    }

    @Test func posesStartAndEndNeutral() {
        for effect in ReactionEffect.allCases {
            for direction: Float in [1, -1] {
                for calm in [false, true] {
                    for progress: Float in [0, 1] {
                        let result = effect.pose(progress, direction: direction, calm: calm)
                        #expect(isNeutral(result), "\(effect) p=\(progress) dir=\(direction) calm=\(calm)")
                    }
                }
            }
        }
    }

    @Test func posesActuallyMove() {
        for effect in ReactionEffect.allCases where effect != .punch {
            let moves = [Float(0.25), 0.5, 0.75].contains { progress in
                !isNeutral(effect.pose(progress, direction: 1, calm: false))
            }
            #expect(moves, "\(effect)")
        }
    }

    @Test func calmReducesRotation() {
        let wild = ReactionEffect.dizzy.pose(0.5, direction: 1, calm: false).pose.rotation
        let calm = ReactionEffect.dizzy.pose(0.5, direction: 1, calm: true).pose.rotation
        #expect(abs(calm.angle) < abs(wild.angle))
    }

    @Test func wordsAreShort() {
        for effect in ReactionEffect.allCases {
            #expect(String(localized: effect.word).count <= 12, "\(effect)")
        }
    }

    @Test func punchKeepsItsOwnSoundAndBurst() {
        #expect(ReactionEffect.punch.sound == nil)
        #expect(ReactionEffect.punch.particle == nil)
        #expect(ReactionEffect.punch.haptic.taps == 0)
        for effect in ReactionEffect.allCases where effect != .punch {
            #expect(effect.sound?.hasPrefix("fx_") == true, "\(effect)")
            #expect(effect.haptic.taps >= 1, "\(effect)")
        }
    }

    @Test func worldModeUsesResolvedGestureReaction() {
        #expect(GhostGesture.smile.resolved(faceCamera: false).reaction == .pose)
        #expect(GhostGesture.cheekPuff.resolved(faceCamera: false).reaction == .blow)
    }

    @Test func blowDirectionPointsAwayFromFace() {
        #expect(ReactionEffect.blowDirection(ghostX: 300, faceX: 200, width: 400, previous: 1) == 1)
        #expect(ReactionEffect.blowDirection(ghostX: 100, faceX: 200, width: 400, previous: 1) == -1)
        // Tepat di depan wajah: bergantian
        #expect(ReactionEffect.blowDirection(ghostX: 210, faceX: 200, width: 400, previous: 1) == -1)
        #expect(ReactionEffect.blowDirection(ghostX: 210, faceX: 200, width: 400, previous: -1) == 1)
        #expect(ReactionEffect.blowDirection(ghostX: nil, faceX: 200, width: 400, previous: 1) == -1)
        #expect(ReactionEffect.blowDirection(ghostX: 300, faceX: nil, width: 400, previous: -1) == 1)
    }

    @Test func poseDirectionFollowsWhereScreenRightPoints() {
        // Kamera depan: sumbu +X titik muncul tampak ke kiri layar, jadi arahnya dibalik
        #expect(ReactionEffect.poseDirection(screenDirection: 1, screenRightInPose: [-1, 0, 0]) == -1)
        #expect(ReactionEffect.poseDirection(screenDirection: -1, screenRightInPose: [-0.9, 0.1, 0]) == 1)
        #expect(ReactionEffect.poseDirection(screenDirection: 1, screenRightInPose: [1, 0, 0]) == 1)
        #expect(ReactionEffect.poseDirection(screenDirection: -1, screenRightInPose: nil) == -1)
    }

    @Test func bonkSparksSplashBothWays() {
        // Hanya tiup yang mengikuti arah dorongan; percikan bonk ke kedua sisi
        #expect(ReactionEffect.bonk.particle?.spread == .splash)
        let sideways = ReactionEffect.allCases.filter { $0.particle?.spread == .sideways }
        #expect(sideways == [.blow])
    }
}
