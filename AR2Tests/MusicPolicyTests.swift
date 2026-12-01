//
//  MusicPolicyTests.swift
//  AR2Tests
//

import Testing
@testable import AR2

struct MusicPolicyTests {
    @Test func musicPlaysOnlyWhenEnabledActiveAndNotSuppressed() {
        for enabled in [false, true] {
            for appActive in [false, true] {
                for suppressed in [false, true] {
                    let expected = enabled && appActive && !suppressed
                    #expect(MusicPolicy.shouldPlay(enabled: enabled, appActive: appActive, suppressed: suppressed) == expected,
                            "enabled=\(enabled) active=\(appActive) suppressed=\(suppressed)")
                }
            }
        }
    }

    @Test func fadeInContinuesFromTheCurrentVolume() {
        // Keluar AR saat lagu masih memudar: lanjut dari volume sekarang, bukan dari 0
        #expect(MusicPolicy.fadeInStartVolume(isPlaying: true, currentVolume: 0.4) == 0.4)
        #expect(MusicPolicy.fadeInStartVolume(isPlaying: false, currentVolume: 0.4) == 0)
    }
}
