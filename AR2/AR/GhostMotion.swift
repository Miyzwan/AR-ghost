//
//  GhostMotion.swift
//  AR2
//

import Foundation
import simd

/// Pose hantu relatif terhadap titik muncul (`BodySpot`).
struct GhostPose: Equatable {
    var position: SIMD3<Float>
    var rotation: simd_quatf
    /// Pengali skala terhadap ukuran normal hantu (1 = normal, 0 = tersembunyi).
    var scale: Float
    /// Regangan tinggi (squash and stretch): >1 memanjang, <1 memipih. Lebar diatur pemanggil
    /// sebesar 1/√stretch supaya volumenya terasa tetap.
    var stretch: Float = 1
}

/// State machine animasi hantu. Murni (tanpa RealityKit) supaya bisa diuji.
/// Semua timer berbasis timestamp, jadi tidak ada callback yang tertinggal setelah layar AR ditutup.
struct GhostMotion {
    /// Ukuran gerak per mode. Pose dihitung relatif terhadap titik muncul (`BodySpot`);
    /// pemanggil yang menempatkan, memutar, dan menskalakan titik itu.
    struct Layout {
        /// Posisi awal relatif titik muncul, sebelum hantu naik.
        var riseOffset: SIMD3<Float>
        var knockDistance: Float
        /// Tinggi hantu (meter), pengali offset gerak khas.
        var height: Float

        /// Jumpscare: titik tujuan melesat relatif titik muncul (meter; +Z ke arah kamera).
        var lungeOffset: SIMD3<Float>

        /// Mode wajah: hantu muncul dari belakang kepala lalu naik.
        static let face = Layout(riseOffset: [0, -0.2, -0.05], knockDistance: 0.35, height: 0.2, lungeOffset: [0, -0.05, 0.25])

        /// Mode dunia: hantu naik dari permukaan datar lalu melayang di atasnya.
        static let world = Layout(riseOffset: [0, -0.3, 0], knockDistance: 0.6, height: 0.45, lungeOffset: [0, 0.1, 0.6])
    }

    /// Durasi tiap fase. `.story` memakai konstanta lama; `.arcade` jauh lebih cepat untuk ronde kilat.
    struct Tempo {
        var wait: TimeInterval
        var rise: TimeInterval
        var knock: TimeInterval
        var knockPause: TimeInterval
        var returning: TimeInterval
        var shrink: TimeInterval
        var grow: TimeInterval
        var celebrate: TimeInterval
        var nudge: TimeInterval

        static let story = Tempo(
            wait: GhostMotion.waitDuration, rise: GhostMotion.riseDuration, knock: GhostMotion.knockDuration,
            knockPause: GhostMotion.knockPauseDuration, returning: GhostMotion.returnDuration,
            shrink: GhostMotion.shrinkDuration, grow: GhostMotion.growDuration,
            celebrate: GhostMotion.celebrateDuration, nudge: GhostMotion.nudgeDuration
        )

        static let arcade = Tempo(
            wait: 0.5, rise: 1.2, knock: 0.3, knockPause: 0.2, returning: 0.4,
            shrink: 0.25, grow: 0.25, celebrate: 0.35, nudge: 0.6
        )
    }

    enum Phase: Equatable {
        case waiting
        case rising
        case idle
        case knockedAway   // Terlempar karena dipukul
        case knockedPause  // Diam sebentar di posisi terlempar
        case returning     // Kembali melayang ke posisi semula
        case celebrating   // Senang karena gestur pengguna benar
        case nudging       // Mencari perhatian saat pengguna lama tidak bergerak
        case shrinking     // Menghilang ke dalam asap (ganti wujud atau pindah titik)
        case hidden        // Menunggu model baru dimuat atau titik baru dipasang
        case growing       // Muncul kembali dari asap
        case lunging       // Jumpscare: melesat ke kamera, membesar, bergetar, lalu hilang
        case reacting      // Terkena jurus pemain (`ReactionEffect`): jeda beku lalu efek khas

        /// Gestur pemain dibaca di fase ini. Termasuk fase terlempar: perintah berikutnya sudah
        /// berjalan selagi hantu kembali dari pukulan.
        var acceptsGestures: Bool {
            switch self {
            case .idle, .celebrating, .nudging, .reacting, .knockedAway, .knockedPause, .returning: true
            case .waiting, .rising, .shrinking, .hidden, .growing, .lunging: false
            }
        }
    }

    static let waitDuration: TimeInterval = 1.0
    static let riseDuration: TimeInterval = 2.0
    static let knockDuration: TimeInterval = 0.5
    static let knockPauseDuration: TimeInterval = 1.0
    static let returnDuration: TimeInterval = 1.5
    static let punchCooldown: TimeInterval = 0.5
    static let shrinkDuration: TimeInterval = 1.0
    static let growDuration: TimeInterval = 1.0
    static let celebrateDuration: TimeInterval = 0.9
    static let nudgeDuration: TimeInterval = 0.8
    static let transformCooldown: TimeInterval = 3.0
    static let lungeDuration: TimeInterval = 0.25
    static let lungeHold: TimeInterval = 0.6
    static let lungeScale: Float = 2.5

    let layout: Layout
    let tempo: Tempo
    /// Gerak khas wujud yang sedang tampil; diganti saat model ditukar.
    var style: MotionStyle
    /// 0...1: seberapa dekat pengguna dengan gestur yang diminta. Hantu condong, membesar,
    /// dan bergetar penuh harap.
    var anticipation: Float = 0
    /// Reduce Motion: jeda beku dipersingkat, putaran efek dikecilkan.
    var reduceMotion = false
    private(set) var reaction: ReactionEffect = .pose
    private var reactionDirection: Float = 1
    /// Offset pose terakhir (tanpa gerak khas), titik awal efek supaya hantu tidak melompat.
    private var reactionFrom: SIMD3<Float> = .zero
    private var reactionFromRotation = simd_quatf(angle: 0, axis: [0, 1, 0])
    private var reactionFromScale: Float = 1
    private var lastOffset: SIMD3<Float> = .zero
    private var lastRotation = simd_quatf(angle: 0, axis: [0, 1, 0])
    private var lastScale: Float = 1
    private(set) var phase: Phase = .waiting
    private(set) var knockDirection: SIMD3<Float> = .zero
    private var phaseStart: TimeInterval
    private var punchReadyAt: TimeInterval = 0
    private var transformReadyAt: TimeInterval = 0

    init(layout: Layout, style: MotionStyle, startTime: TimeInterval, tempo: Tempo = .story) {
        self.layout = layout
        self.tempo = tempo
        self.style = style
        self.phaseStart = startTime
    }

    func canPunch(at now: TimeInterval) -> Bool {
        phase == .idle && now >= punchReadyAt
    }

    func canTransform(at now: TimeInterval) -> Bool {
        phase == .idle && now >= transformReadyAt
    }

    /// Memukul hantu ke arah `direction` (ruang anchor). Mengembalikan `false` jika sedang tidak bisa dipukul.
    @discardableResult
    mutating func punch(direction: SIMD3<Float>, at now: TimeInterval) -> Bool {
        guard canPunch(at: now), simd_length(direction) > 0.0001 else { return false }
        knockDirection = simd_normalize(direction)
        enter(.knockedAway, at: now)
        return true
    }

    /// Ganti wujud: hantu menyusut lalu tetap tersembunyi sampai `reveal(at:)` dipanggil.
    @discardableResult
    mutating func beginTransform(at now: TimeInterval) -> Bool {
        guard canTransform(at: now) else { return false }
        enter(.shrinking, at: now)
        return true
    }

    /// Pindah titik: sama seperti ganti wujud, tetapi tanpa jeda tepuk.
    @discardableResult
    mutating func beginRelocation(at now: TimeInterval) -> Bool {
        guard phase == .idle else { return false }
        enter(.shrinking, at: now)
        return true
    }

    /// Reaksi senang singkat (finale). Boleh memotong jurus terakhir, mulai dari pose terakhirnya.
    @discardableResult
    mutating func celebrate(at now: TimeInterval) -> Bool {
        guard phase == .idle || phase == .reacting else { return false }
        rememberLastPose()
        enter(.celebrating, at: now)
        return true
    }

    /// Jurus pemain mengenai hantu. Memotong reaksi, sorakan, colekan, atau pentalan yang sedang
    /// berjalan dan mulai dari pose terakhir. Pukul tidak memakai ini: geraknya sudah `punch`.
    @discardableResult
    mutating func react(_ effect: ReactionEffect, direction: Float = 1, at now: TimeInterval) -> Bool {
        guard effect != .punch else { return false }
        switch phase {
        case .idle, .celebrating, .nudging, .reacting, .knockedAway, .knockedPause, .returning:
            // Memotong pentalan tinju tetap menjaga jeda sebelum tinju berikutnya
            if [.knockedAway, .knockedPause, .returning].contains(phase) {
                punchReadyAt = max(punchReadyAt, now + effect.duration + Self.punchCooldown)
            }
            reaction = effect
            reactionDirection = direction < 0 ? -1 : 1
            rememberLastPose()
            enter(.reacting, at: now)
            return true
        case .waiting, .rising, .shrinking, .hidden, .growing, .lunging:
            return false
        }
    }

    /// Dua loncatan kecil sambil bergoyang, untuk mengingatkan pengguna.
    @discardableResult
    mutating func nudge(at now: TimeInterval) -> Bool {
        guard phase == .idle else { return false }
        enter(.nudging, at: now)
        return true
    }

    /// Menghilang dalam asap dari fase terlihat apa pun (akhir ronde tanpa jumpscare). Tetap
    /// tersembunyi sampai `reveal(at:)`.
    @discardableResult
    mutating func vanish(at now: TimeInterval) -> Bool {
        guard ![.waiting, .hidden, .lunging, .shrinking].contains(phase) else { return false }
        enter(.shrinking, at: now)
        return true
    }

    /// Jumpscare akhir ronde. Setelah `lungeDuration + lungeHold` hantu masuk `.hidden`.
    @discardableResult
    mutating func lunge(at now: TimeInterval) -> Bool {
        guard ![.waiting, .hidden, .lunging].contains(phase) else { return false }
        enter(.lunging, at: now)
        return true
    }

    /// Dipanggil setelah model baru atau titik baru terpasang selama fase `.hidden`.
    mutating func reveal(at now: TimeInterval) {
        guard phase == .hidden else { return }
        enter(.growing, at: now)
    }

    /// Memajukan fase sesuai waktu lalu menghitung pose untuk frame ini, relatif terhadap titik muncul.
    mutating func update(at now: TimeInterval) -> GhostPose {
        advancePhase(at: now)
        let pose = currentPose(at: now)
        lastOffset = pose.position - style.pose(at: now).offset * layout.height
        lastRotation = pose.rotation
        lastScale = pose.scale
        return pose
    }

    /// Titik awal gerak baru: posisi, putaran, dan skala terakhir, supaya hantu tidak tersentak.
    private mutating func rememberLastPose() {
        reactionFrom = lastOffset
        reactionFromRotation = lastRotation
        reactionFromScale = lastScale
    }

    /// Dari pose terakhir menuju pose gerak baru, `settle` 0...1.
    private func blendFromLast(_ rotation: simd_quatf, _ scale: Float, settle: Float) -> (rotation: simd_quatf, scale: Float) {
        (simd_slerp(reactionFromRotation, rotation, settle), reactionFromScale + (scale - reactionFromScale) * settle)
    }

    private var hitStopDuration: TimeInterval {
        reduceMotion ? ReactionEffect.hitStop / 2 : ReactionEffect.hitStop
    }

    private func currentPose(at now: TimeInterval) -> GhostPose {
        let elapsed = now - phaseStart
        // Gerak khas wujud ini, berjalan terus di semua fase
        let stylePose = style.pose(at: now)
        let drift = stylePose.offset * layout.height
        let sway = stylePose.rotation
        let styleScale = stylePose.scale

        switch phase {
        case .waiting:
            return GhostPose(position: layout.riseOffset, rotation: sway, scale: 0)

        case .rising:
            let p = progress(elapsed, tempo.rise)
            let eased = p < 0.5 ? 2 * p * p : 1 - pow(-2 * p + 2, 2) / 2
            let position = layout.riseOffset * (1 - eased) + drift * eased
            // Muncul perlahan di awal perjalanan naik, memanjang selagi melesat
            return GhostPose(position: position, rotation: sway, scale: min(p / 0.3, 1) * styleScale, stretch: 1 + 0.2 * sin(p * .pi))

        case .idle:
            // Penuh harap saat gestur hampir selesai: condong ke penonton, membesar, dan bergetar
            let a = min(max(anticipation, 0), 1)
            let lean = SIMD3<Float>(0, 0.05, 0.15) * layout.height * a
            let tremble = simd_quatf(angle: sin(Float(now) * 45) * 0.06 * a, axis: [0, 0, 1])
            return GhostPose(position: drift + lean, rotation: tremble * sway, scale: styleScale * (1 + 0.15 * a), stretch: 1 + 0.1 * a)

        case .celebrating:
            let p = progress(elapsed, tempo.celebrate)
            let reaction = style.celebration(p)
            let settle = 1 - pow(1 - p, 3)
            let blended = blendFromLast(reaction.pose.rotation * sway, styleScale * reaction.pose.scale, settle: settle)
            return GhostPose(
                position: drift + reactionFrom * (1 - settle) + reaction.pose.offset * layout.height,
                rotation: blended.rotation,
                scale: blended.scale,
                stretch: reaction.stretch
            )

        case .reacting:
            // Jeda beku: tertahan memipih di posisi terakhir, lalu efek berjalan dari sana
            guard elapsed >= hitStopDuration else {
                return GhostPose(position: drift + reactionFrom, rotation: reactionFromRotation, scale: reactionFromScale, stretch: 0.8)
            }
            let p = progress(elapsed - hitStopDuration, reaction.duration - hitStopDuration)
            let settle = 1 - pow(1 - p, 3)
            let effect = reaction.pose(p, direction: reactionDirection, calm: reduceMotion)
            // Pipih jeda beku memudar pelan supaya tidak meloncat
            let impact = 1 - 0.2 * (1 - p) * (1 - p)
            let blended = blendFromLast(effect.pose.rotation * sway, styleScale * effect.pose.scale, settle: settle)
            return GhostPose(
                position: drift + reactionFrom * (1 - settle) + effect.pose.offset * layout.height,
                rotation: blended.rotation,
                scale: blended.scale,
                stretch: effect.stretch * impact
            )

        case .nudging:
            let p = progress(elapsed, tempo.nudge)
            // Dua loncatan kecil sambil bergoyang: "hei, aku di sini!"
            let hop = abs(sin(p * 2 * .pi)) * 0.18 * layout.height
            let wiggle = simd_quatf(angle: 0.35 * sin(p * 4 * .pi) * (1 - p), axis: [0, 0, 1])
            return GhostPose(position: drift + [0, hop, 0], rotation: wiggle * sway, scale: styleScale, stretch: 1 + 0.15 * cos(p * 4 * .pi) * (1 - p))

        case .knockedAway, .knockedPause:
            let p = phase == .knockedPause ? 1 : progress(elapsed, tempo.knock)
            // Easing: cepat di awal lalu melambat (efek terlempar)
            let eased = 1 - pow(1 - p, 3)
            let position = drift + knockDirection * layout.knockDistance * eased
            // Berputar lucu 2x di sumbu pukulan
            let tumbleAxis = simd_normalize(SIMD3<Float>(-knockDirection.y, knockDirection.x, 0.3))
            let tumble = simd_quatf(angle: eased * .pi * 4, axis: tumbleAxis)
            // Membesar saat kaget, lalu kembali normal
            let scale = 1 + 0.3 * sin(eased * .pi)
            return GhostPose(position: position, rotation: tumble * sway, scale: scale)

        case .returning:
            let p = progress(elapsed, tempo.returning)
            // Cubic ease-out: monoton naik dari 0 ke 1, tidak pernah overshoot
            let baseEased = 1 - pow(1 - p, 3)
            // Wobble kecil yang meluruh menjelang akhir
            let wobbleDecay = (1 - p) * (1 - p)
            let wobbleOffset = wobbleDecay * 0.08 * sin(p * .pi * 5)
            let knockedPosition = drift + knockDirection * layout.knockDistance
            let mainPosition = knockedPosition + (drift - knockedPosition) * baseEased
            let wobbleAngle = wobbleDecay * 0.4 * sin(Float(elapsed) * 10)
            let scale = 1 + wobbleDecay * 0.12 * sin(p * .pi * 4)
            return GhostPose(
                position: mainPosition + knockDirection * wobbleOffset,
                rotation: simd_quatf(angle: wobbleAngle, axis: [0, 1, 0]) * sway,
                scale: scale
            )

        case .shrinking:
            let p = progress(elapsed, tempo.shrink)
            // Berputar makin cepat selagi tersedot asap
            let spin = simd_quatf(angle: Float(elapsed) * 15, axis: [0, 1, 0])
            // Memanjang tipis seperti tersedot ke atas
            return GhostPose(position: drift, rotation: spin * sway, scale: 1 - p * p, stretch: 1 + 0.6 * p)

        case .hidden:
            return GhostPose(position: drift, rotation: sway, scale: 0)

        case .growing:
            let p = progress(elapsed, tempo.grow)
            let bounce = sin(p * .pi * 2.5) * exp(-p * 3)
            // Memantul seperti jeli saat muncul
            return GhostPose(position: drift, rotation: sway, scale: (p + bounce * 0.3) * styleScale, stretch: 1 + 0.4 * bounce)

        case .lunging:
            // Melesat cepat (ease-out) ke depan kamera sambil membesar, lalu bergetar di sana
            let p = progress(elapsed, Self.lungeDuration)
            let eased = 1 - pow(1 - p, 3)
            let shake = elapsed > Self.lungeDuration ? Float(1) : 0
            let tremble = simd_quatf(angle: sin(Float(now) * 60) * 0.12 * shake, axis: [0, 0, 1])
            return GhostPose(
                position: drift + layout.lungeOffset * eased,
                rotation: tremble * sway,
                scale: 1 + (Self.lungeScale - 1) * eased,
                stretch: 1 + 0.25 * sin(p * .pi)
            )
        }
    }

    // MARK: - Private

    private mutating func enter(_ newPhase: Phase, at time: TimeInterval) {
        phase = newPhase
        phaseStart = time
    }

    /// Fase berikutnya beserta durasi fase saat ini; `nil` jika fase menunggu aksi dari luar.
    private func nextStep() -> (phase: Phase, after: TimeInterval)? {
        switch phase {
        case .waiting: (.rising, tempo.wait)
        case .rising: (.idle, tempo.rise)
        case .knockedAway: (.knockedPause, tempo.knock)
        case .knockedPause: (.returning, tempo.knockPause)
        case .returning: (.idle, tempo.returning)
        case .celebrating: (.idle, tempo.celebrate)
        case .nudging: (.idle, tempo.nudge)
        case .reacting: (.idle, reaction.duration)
        case .shrinking: (.hidden, tempo.shrink)
        case .growing: (.idle, tempo.grow)
        case .lunging: (.hidden, Self.lungeDuration + Self.lungeHold)
        case .idle, .hidden: nil
        }
    }

    private mutating func advancePhase(at now: TimeInterval) {
        while let step = nextStep(), now - phaseStart >= step.after {
            let end = phaseStart + step.after
            if phase == .returning { punchReadyAt = end + Self.punchCooldown }
            if phase == .growing { transformReadyAt = end + Self.transformCooldown }
            enter(step.phase, at: end)
        }
    }

    private func progress(_ elapsed: TimeInterval, _ duration: TimeInterval) -> Float {
        Float(min(max(elapsed / duration, 0), 1))
    }
}
