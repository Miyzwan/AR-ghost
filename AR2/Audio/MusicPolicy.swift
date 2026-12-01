//
//  MusicPolicy.swift
//  AR2
//

/// Kapan lagu Home boleh berbunyi. Di layar AR lagu ditekan (`suppressed`): irama ronde yang
/// menggantikannya.
nonisolated enum MusicPolicy {
    static func shouldPlay(enabled: Bool, appActive: Bool, suppressed: Bool) -> Bool {
        enabled && appActive && !suppressed
    }
}
