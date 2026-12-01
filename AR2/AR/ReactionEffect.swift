//
//  ReactionEffect.swift
//  AR2
//

import Foundation
import simd

/// Getaran yang menyertai satu efek: bobot ketukan dan berapa kali diketuk.
struct ReactionHaptic: Equatable {
    enum Weight: Equatable {
        case light, medium, heavy
    }

    let weight: Weight
    let taps: Int
}

/// Partikel bergambar yang menyembur dari hantu saat efek dimainkan.
struct ReactionParticle: Equatable {
    enum Spread: Equatable {
        /// Naik pelan ke atas (hati, asap).
        case rise
        /// Menyembur ke samping searah dorongan.
        case sideways
        /// Cincin kejut yang melebar.
        case ring
        /// Berputar di atas kepala hantu.
        case orbit
        /// Memercik ke segala arah.
        case burst
        /// Memercik mendatar ke kiri dan kanan sekaligus.
        case splash
    }

    /// Emoji yang dirender jadi tekstur; `nil` berarti partikel bulat polos.
    let symbol: String?
    /// RGB 0...1.
    let color: SIMD3<Float>
    let spread: Spread
    let count: Int
}

/// "Jurus": akibat khas gestur pemain ke hantu. Murni supaya bisa diuji.
/// Gerak efek relatif terhadap titik muncul, dalam satuan tinggi hantu (seperti `StylePose`).
enum ReactionEffect: CaseIterable, Equatable {
    case blow, love, scare, dizzy, bonk, tickle, pose, highFive, punch, freeze
    /// Jebakan berhasil dilewati: hantu kesal karena tidak tertipu.
    case hmph

    /// Hantu ditahan sesaat dalam pose "terkena" sebelum efek berjalan.
    static let hitStop: TimeInterval = 0.07

    /// Lama efek, termasuk jeda beku. Pukul memakai gerak terlempar milik `GhostMotion`.
    var duration: TimeInterval {
        switch self {
        case .blow, .dizzy, .pose, .freeze: 0.45
        case .love, .scare, .bonk, .highFive: 0.4
        case .tickle: 0.35
        case .hmph: 0.3
        case .punch: 0
        }
    }

    /// Pose efek pada `progress` 0...1 (setelah jeda beku). Netral di 0 dan 1.
    /// - Parameters:
    ///   - direction: +1 ke kanan layar, -1 ke kiri (tiup, kaget, geli).
    ///   - calm: Reduce Motion: putaran dan goyangan dikecilkan.
    func pose(_ progress: Float, direction: Float, calm: Bool) -> (pose: StylePose, stretch: Float) {
        let p = min(max(progress, 0), 1)
        let arc = sin(p * .pi)
        let eased = p * p * (3 - 2 * p)
        let wobble: Float = calm ? 0.3 : 1

        switch self {
        case .blow:
            // Terdorong menjauh sambil berputar dan memanjang, lalu melayang balik
            let spin = calm ? 0.3 * arc * direction : direction * 2 * .pi * eased
            return (StylePose(offset: [0.9 * direction * arc, 0.15 * arc, -0.2 * arc], rotation: euler(yaw: spin)), 1 + 0.35 * arc)

        case .love:
            // Membesar sedikit lalu bergoyang malu ke kiri-kanan
            return (StylePose(
                offset: [0, 0.08 * arc, 0.05 * arc],
                rotation: euler(roll: wobble * 0.25 * sin(p * 4 * .pi) * arc),
                scale: 1 + 0.2 * arc
            ), 1 + 0.08 * sin(p * 2 * .pi))

        case .scare:
            // Melompat mundur, menciut, dan gemetar
            let tremble = sin(p * 60) * arc
            return (StylePose(
                offset: [0.03 * tremble - 0.1 * direction * arc, 0.15 * arc, -0.3 * arc],
                rotation: euler(yaw: wobble * 0.15 * sin(p * 50) * arc),
                scale: 1 - 0.25 * arc
            ), 1 + 0.2 * arc)

        case .dizzy:
            // Berputar dua kali sambil oleng
            let spin = calm ? 0.4 * arc : 4 * .pi * eased
            return (StylePose(rotation: euler(yaw: spin, roll: wobble * 0.3 * arc * sin(p * 6 * .pi))), 1)

        case .bonk:
            // Gepeng dari atas, lalu memantul tinggi
            if p < 0.35 {
                return (StylePose(), 1 - 0.5 * sin(p / 0.35 * .pi / 2))
            }
            let q = (p - 0.35) / 0.65
            let stretch = 1 + 0.2 * sin(q * .pi) - 0.5 * pow(1 - q, 3)
            return (StylePose(offset: [0, 0.35 * sin(q * .pi), 0]), stretch)

        case .tickle:
            // Terpental kecil sambil menggeliat
            let squirm = sin(p * 8 * .pi) * arc
            return (StylePose(offset: [0.15 * direction * arc, 0.08 * arc, 0], rotation: euler(roll: wobble * 0.35 * squirm)), 1 + 0.12 * squirm)

        case .pose:
            // Salto kecil di udara lalu "ting"
            let flip = calm ? 0.3 * arc : 2 * .pi * eased
            return (StylePose(offset: [0, 0.25 * arc, 0], rotation: euler(pitch: flip), scale: 1 + 0.1 * arc), 1 + 0.15 * arc)

        case .highFive:
            // Melompat ke kamera, menempel sesaat, lalu memantul balik
            return (StylePose(
                offset: [0, 0.05 * arc, 0.5 * arc],
                rotation: euler(pitch: wobble * -0.3 * arc),
                scale: 1 + 0.15 * arc
            ), 1 - 0.25 * pow(arc, 6))

        case .freeze:
            // Membeku kaku dan menggigil, lalu "pecah" bebas di akhir
            let shiver = sin(p * 80) * arc
            let crack: Float = p > 0.75 ? 0.1 * sin((p - 0.75) / 0.25 * .pi) : 0
            return (StylePose(
                offset: [0.015 * shiver, 0, 0],
                rotation: euler(yaw: wobble * 0.05 * sin(p * 70) * arc),
                scale: 1 + crack
            ), 1 - 0.1 * arc)

        case .hmph:
            // Menghentak kesal sambil menggeleng
            return (StylePose(offset: [0, -0.05 * arc, 0], rotation: euler(yaw: wobble * 0.2 * sin(p * 4 * .pi) * arc)), 1 - 0.2 * sin(p * 2 * .pi) * arc)

        case .punch:
            return (StylePose(), 1)
        }
    }

    /// Seruan yang meletup di atas hantu. Pendek (≤ 12 karakter).
    var word: LocalizedStringResource {
        switch self {
        case .blow: "Fwoosh!"
        case .love: "Aww!"
        case .scare: "Eek!"
        case .dizzy: "Woozy!"
        case .bonk: "Bonk!"
        case .tickle: "Hihi!"
        case .pose: "Nice!"
        case .highFive: "High five!"
        case .punch: "Pow!"
        case .freeze: "Brrr!"
        case .hmph: "Hmph!"
        }
    }

    /// Nama `.wav` di `AR2/Assets/Sounds`. Pukul memakai `punch.mp3` yang sudah diputar saat memukul.
    var sound: String? {
        switch self {
        case .blow: "fx_blow"
        case .love: "fx_love"
        case .scare: "fx_scare"
        case .dizzy: "fx_dizzy"
        case .bonk: "fx_bonk"
        case .tickle: "fx_tickle"
        case .pose: "fx_pose"
        case .highFive: "fx_highfive"
        case .freeze: "fx_freeze"
        case .hmph: "fx_hmph"
        case .punch: nil
        }
    }

    /// Pukul sudah bergetar keras lewat `punchCount`, jadi tidak menambah getaran.
    var haptic: ReactionHaptic {
        switch self {
        case .blow, .hmph: ReactionHaptic(weight: .light, taps: 1)
        case .love, .tickle: ReactionHaptic(weight: .light, taps: 2)
        case .dizzy: ReactionHaptic(weight: .light, taps: 3)
        case .scare, .pose, .freeze: ReactionHaptic(weight: .medium, taps: 1)
        case .bonk, .highFive: ReactionHaptic(weight: .heavy, taps: 1)
        case .punch: ReactionHaptic(weight: .heavy, taps: 0)
        }
    }

    /// Pukul memakai semburan aura yang sudah ada.
    var particle: ReactionParticle? {
        switch self {
        case .blow: ReactionParticle(symbol: "💨", color: [0.9, 0.95, 1], spread: .sideways, count: 24)
        case .love: ReactionParticle(symbol: "❤️", color: [1, 0.35, 0.5], spread: .rise, count: 18)
        case .scare: ReactionParticle(symbol: "💦", color: [0.5, 0.8, 1], spread: .burst, count: 20)
        case .dizzy: ReactionParticle(symbol: "⭐", color: [1, 0.9, 0.3], spread: .orbit, count: 12)
        case .bonk: ReactionParticle(symbol: "💥", color: [1, 0.6, 0.2], spread: .splash, count: 16)
        case .tickle: ReactionParticle(symbol: "💫", color: [1, 0.8, 1], spread: .burst, count: 16)
        case .pose: ReactionParticle(symbol: "✨", color: [1, 0.95, 0.6], spread: .burst, count: 24)
        case .highFive: ReactionParticle(symbol: nil, color: [1, 1, 1], spread: .ring, count: 60)
        case .freeze: ReactionParticle(symbol: "❄️", color: [0.6, 0.9, 1], spread: .burst, count: 20)
        case .hmph: ReactionParticle(symbol: "☁️", color: [0.7, 0.7, 0.75], spread: .rise, count: 10)
        case .punch: nil
        }
    }

    /// Arah tiup di layar: menjauh dari wajah pemain. Bila hantu tepat di depan wajah (dalam 10%
    /// lebar layar) atau posisinya belum diketahui, arahnya bergantian dari `previous`.
    static func blowDirection(ghostX: CGFloat?, faceX: CGFloat?, width: CGFloat, previous: Float) -> Float {
        guard let ghostX, let faceX, abs(ghostX - faceX) >= 0.1 * width else { return -previous }
        return ghostX > faceX ? 1 : -1
    }

    /// Arah di ruang pose titik muncul untuk arah layar `screenDirection` (±1). `screenRightInPose`
    /// adalah arah "kanan layar" dalam ruang pose; di kamera depan sumbu +X bisa tampak ke kiri.
    static func poseDirection(screenDirection: Float, screenRightInPose: SIMD3<Float>?) -> Float {
        guard let screenRightInPose, screenRightInPose.x < 0 else { return screenDirection }
        return -screenDirection
    }

    private func euler(pitch: Float = 0, yaw: Float = 0, roll: Float = 0) -> simd_quatf {
        simd_quatf(angle: yaw, axis: [0, 1, 0])
            * simd_quatf(angle: pitch, axis: [1, 0, 0])
            * simd_quatf(angle: roll, axis: [0, 0, 1])
    }
}

extension GhostGesture {
    /// Efek yang dipicu gestur ini saat berhasil.
    var reaction: ReactionEffect {
        switch self {
        case .cheekPuff, .wave: .blow
        case .smile, .kiss: .love
        case .mouthOpen, .eyebrowRaise, .tongueOut: .scare
        case .shakeHead, .tiltHead, .hideFace: .dizzy
        case .nod, .fist: .bonk
        case .point, .pinch, .touchGhost: .tickle
        case .wink, .peace, .thumbsUp, .clap: .pose
        case .openPalm: .highFive
        case .punch: .punch
        case .holdStill: .freeze
        }
    }
}
