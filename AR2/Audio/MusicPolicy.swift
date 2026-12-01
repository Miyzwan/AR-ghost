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

    /// Volume awal saat lagu dimunculkan lagi: bila masih berbunyi (keluar AR di tengah pudar),
    /// lanjut dari volume sekarang supaya tidak tiba-tiba senyap.
    static func fadeInStartVolume(isPlaying: Bool, currentVolume: Float) -> Float {
        isPlaying ? currentVolume : 0
    }
}
