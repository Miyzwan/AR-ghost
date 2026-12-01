//
//  RoundPulseTests.swift
//  AR2Tests
//

import AVFoundation
import Foundation
import Testing
@testable import AR2

struct RoundPulseTests {
    private let command = Command(gesture: .smile, isTrap: false, duration: 4)

    @Test func intervalShrinksAsTimeRunsOut() {
        #expect(abs(RoundPulse.interval(timeFraction: 1) - 0.6) < 0.0001)
        #expect(abs(RoundPulse.interval(timeFraction: 0) - 0.3) < 0.0001)
        #expect(abs(RoundPulse.interval(timeFraction: 0.5) - 0.45) < 0.0001)
        #expect(abs(RoundPulse.interval(timeFraction: nil) - 0.6) < 0.0001)
        #expect(abs(RoundPulse.interval(timeFraction: 1.7) - 0.6) < 0.0001)
        #expect(abs(RoundPulse.interval(timeFraction: -0.2) - 0.3) < 0.0001)
    }

    @Test func audibleOnlyWhilePlaying() {
        #expect(RoundPulse.isAudible(.command(command, deadline: 5)))
        #expect(RoundPulse.isAudible(.reacting(until: 5)))
        #expect(RoundPulse.isAudible(.moving))
        #expect(!RoundPulse.isAudible(.intro(until: 5)))
        #expect(!RoundPulse.isAudible(.countdown(until: 5)))
        #expect(!RoundPulse.isAudible(.paused))
        #expect(!RoundPulse.isAudible(.over(.won)))
    }

    @Test func firstBeatIsImmediateThenSpaced() {
        var pulse = PulseScheduler()
        let first = pulse.due(at: 10, audible: true, timeFraction: 1, multiplier: 1, hearts: 3)
        #expect(first == [PulseBeat(kind: .base, volume: 0.7, at: 10)])
        #expect(pulse.due(at: 10.5, audible: true, timeFraction: 1, multiplier: 1, hearts: 3).isEmpty)
        let second = pulse.due(at: 10.6, audible: true, timeFraction: 1, multiplier: 1, hearts: 3)
        #expect(second.map(\.kind) == [.base])
    }

    @Test func comboAddsOffBeat() {
        var pulse = PulseScheduler()
        #expect(pulse.due(at: 10, audible: true, timeFraction: 1, multiplier: 3, hearts: 3).map(\.kind) == [.base])
        let offBeat = pulse.due(at: 10.3, audible: true, timeFraction: 1, multiplier: 3, hearts: 3)
        #expect(offBeat.map(\.kind) == [.high])
        #expect(offBeat.first?.volume == 0.5)
    }

    @Test func maxComboBaseIsLouder() {
        var pulse = PulseScheduler()
        let beats = pulse.due(at: 10, audible: true, timeFraction: 1, multiplier: 5, hearts: 3)
        #expect(beats.first { $0.kind == .base }?.volume == 0.85)
    }

    @Test func lastHeartPlaysHeartbeat() {
        var pulse = PulseScheduler()
        #expect(pulse.due(at: 10, audible: true, timeFraction: 1, multiplier: 1, hearts: 1).map(\.kind) == [.heart])
        #expect(pulse.due(at: 10.12, audible: true, timeFraction: 1, multiplier: 1, hearts: 1).map(\.kind) == [.heart])
        #expect(pulse.due(at: 10.6, audible: true, timeFraction: 1, multiplier: 1, hearts: 1).allSatisfy { $0.kind == .heart })
    }

    @Test func silenceResetsTheBar() {
        var pulse = PulseScheduler()
        _ = pulse.due(at: 10, audible: true, timeFraction: 1, multiplier: 1, hearts: 3)
        #expect(pulse.due(at: 10.2, audible: false, timeFraction: 1, multiplier: 1, hearts: 3).isEmpty)
        let resumed = pulse.due(at: 10.3, audible: true, timeFraction: 1, multiplier: 1, hearts: 3)
        #expect(resumed == [PulseBeat(kind: .base, volume: 0.7, at: 10.3)])
    }

    @Test func longFrameGapDoesNotBurstBeats() {
        var pulse = PulseScheduler()
        _ = pulse.due(at: 10, audible: true, timeFraction: 1, multiplier: 1, hearts: 3)
        let afterGap = pulse.due(at: 13, audible: true, timeFraction: 1, multiplier: 1, hearts: 3)
        #expect(afterGap.count <= 1)
    }

    @Test func beatsNameTheirSounds() {
        #expect(PulseBeat(kind: .base, volume: 1, at: 0).sound == "fx_beat")
        #expect(PulseBeat(kind: .high, volume: 1, at: 0).sound == "fx_beat_hi")
        #expect(PulseBeat(kind: .heart, volume: 1, at: 0).sound == "fx_heart")
    }

    @Test func heartbeatSampleFitsBetweenBeats() throws {
        // Dua detak memakai pemutar yang sama: detak pertama harus selesai sebelum yang kedua
        let url = try #require(Bundle.main.url(forResource: "fx_heart", withExtension: "wav"))
        let file = try AVAudioFile(forReading: url)
        let seconds = Double(file.length) / file.fileFormat.sampleRate
        #expect(seconds <= PulseScheduler.heartGap)
    }
}
