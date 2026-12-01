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
}
