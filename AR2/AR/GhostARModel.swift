//
//  GhostARModel.swift
//  AR2
//

import ARKit
import Combine
import RealityKit
import SwiftUI
import os

/// Otak layar AR: memegang sesi ARKit, entity hantu, animasi, ronde kilat, dan deteksi gestur.
/// SwiftUI hanya membaca properti yang teramati; state per-frame diabaikan oleh Observation.
@Observable
final class GhostARModel: NSObject {
    enum Status: Equatable {
        case loading
        case running
        case unsupported
        case interrupted
        case failed
    }

    let mode: ARMode
    private(set) var status: Status = .loading
    private(set) var activeGhost: Ghost = GhostCatalog.all[0]
    /// Wajah (mode wajah) atau permukaan (mode dunia) sudah ditemukan.
    private(set) var isTargetFound = false
    /// Posisi tangan di layar, hanya diisi di build DEBUG.
    private(set) var handPoint: CGPoint?
    /// Bertambah setiap pukulan berhasil; pemicu haptic.
    private(set) var punchCount = 0
    /// Seruan yang meletup di atas hantu setelah perintah berhasil atau meleset.
    private(set) var cheer: LocalizedStringResource?
    /// Kotak hantu dan wajah di layar, untuk menaruh gelembung; `nil` bila hantu tak terlihat.
    private(set) var screenLayout: ScreenLayout?
    /// Isi HUD ronde (skor, nyawa, perintah, hitung mundur, jeda).
    private(set) var hud = RoundHUDState()
    /// Hasil ronde yang baru selesai; layar hasil tampil selama ini tidak `nil`.
    private(set) var roundSummary: RoundSummary?
    /// Foto akhir ronde (wajah kaget atau pesta), sudah dengan bingkai.
    private(set) var resultPhoto: UIImage?
    #if DEBUG
    /// Nilai sensor mentah untuk mengkalibrasi ambang gestur di perangkat.
    private(set) var debugText = ""
    #endif
    var showGhostInfo = false

    private static let visionInterval: TimeInterval = 0.08 // ~12fps, hemat CPU
    private static let smokeLifetime: TimeInterval = 2.0
    /// Kotak layar diperbarui ~30fps supaya SwiftUI tidak menggambar ulang tiap frame AR.
    private static let layoutInterval: TimeInterval = 1.0 / 30
    /// Data Vision yang lebih tua dari ini tidak dipakai untuk menempatkan hantu.
    private static let visionStaleness: TimeInterval = 0.5
    /// Seberapa cepat hantu di titik yang dilacak mengejar targetnya per frame.
    private static let trackingLerp: Float = 0.2
    /// Lama hantu menunggu telapak terlihat sebelum ronde lanjut dengan posisi perkiraan.
    private static let palmWait: TimeInterval = 2
    /// Jeda dari awal jumpscare/pesta sampai foto diambil, lalu sampai layar hasil muncul.
    private static let lungeSnapshotDelay: TimeInterval = 0.35
    private static let winSnapshotDelay: TimeInterval = 0.5
    private static let resultDelay: TimeInterval = 0.6
    private static let sharedSounds = [
        "sfx_appear", "sfx_vanish", "sfx_tick", "sfx_nudge",
        "fx_blow", "fx_love", "fx_scare", "fx_dizzy", "fx_bonk", "fx_tickle", "fx_pose", "fx_highfive",
        "fx_freeze", "fx_hmph", "fx_combo", "fx_beat", "fx_beat_hi", "fx_heart",
    ]

    private enum PendingSwap {
        case loaded(index: Int, model: Entity)
        case failed
    }

    /// Posisi, putaran, dan skala titik muncul pada anchor induknya.
    /// Kotak di layar dalam point, koordinat `ARView` (layar penuh).
    struct ScreenLayout: Equatable {
        var ghost: CGRect
        /// Wajah pengguna (kamera depan) yang tidak boleh tertutup gelembung.
        var face: CGRect?

        func isClose(to other: ScreenLayout) -> Bool {
            guard ghost.distance(to: other.ghost) < 0.5 else { return false }
            switch (face, other.face) {
            case (nil, nil): return true
            case let (a?, b?): return a.distance(to: b) < 0.5
            default: return false
            }
        }
    }

    private struct Placement {
        var parent: Entity
        var position: SIMD3<Float>
        var rotation: simd_quatf
        var scale: Float
    }

    /// Hasil Vision terakhir, sudah dalam koordinat view (point).
    private struct VisionSnapshot {
        var palms: [CGPoint] = []
        var leftShoulder: CGPoint?
        var rightShoulder: CGPoint?
        var time: TimeInterval = 0
    }

    @ObservationIgnored private weak var arView: ARView?
    @ObservationIgnored private var coachingOverlay: ARCoachingOverlayView?
    /// Anchor wajah (mode wajah) atau permukaan (mode dunia).
    @ObservationIgnored private var anchor: AnchorEntity?
    /// Anchor dunia untuk titik yang dilacak tiap frame (pundak, dada, telapak) dan asap.
    @ObservationIgnored private var worldAnchor: AnchorEntity?
    /// Wadah yang dianimasikan; model hantu menjadi anaknya dan bisa ditukar.
    @ObservationIgnored private var ghostRoot: Entity?
    @ObservationIgnored private var ghostModel: Entity?
    @ObservationIgnored private var activeIndex = 0
    @ObservationIgnored private var motion: GhostMotion?
    @ObservationIgnored private var round: RoundEngine?
    @ObservationIgnored private var tutorial: TutorialScript?
    @ObservationIgnored private var trackingGate = TrackingGate()
    @ObservationIgnored private var spotPicker = SpotPicker(seed: 1)
    /// Hantu sedang pindah karena `.relocate`; `round.arrived` dipanggil setelah ia muncul lagi.
    @ObservationIgnored private var isRelocating = false
    /// Hantu belum bisa menyusut (masih bereaksi); pindah dimulai saat ia diam.
    @ObservationIgnored private var relocationPending = false
    /// Waktu hantu muncul di titik baru.
    @ObservationIgnored private var arrivalStart: TimeInterval?
    /// Ronde sudah berakhir dan animasi akhirnya sedang berjalan.
    @ObservationIgnored private var isEndingRound = false
    @ObservationIgnored private var pendingSnapshot: (outcome: RoundOutcome, at: TimeInterval)?
    @ObservationIgnored private var pendingResult: (summary: RoundSummary, at: TimeInterval)?
    @ObservationIgnored private var commandStartTime: TimeInterval = 0
    @ObservationIgnored private var commandDuration: TimeInterval = 0
    @ObservationIgnored private var lastCountdown: Int?
    @ObservationIgnored private var lastHUDTime: TimeInterval = 0
    /// 0...1 menuju gestur yang diminta (wajah, atau tangan lewat `handGestureProgress`).
    @ObservationIgnored private var gestureProgress: Double = 0
    @ObservationIgnored private var spot: BodySpot
    @ObservationIgnored private var placement: Placement?
    /// Posisi dunia yang dihaluskan untuk titik yang dilacak; `nil` berarti langsung lompat ke target.
    @ObservationIgnored private var trackedPosition: SIMD3<Float>?
    @ObservationIgnored private var isTransforming = false
    @ObservationIgnored private var pendingSwap: PendingSwap?
    @ObservationIgnored private var smoke: Entity?
    @ObservationIgnored private var smokeRemovalTime: TimeInterval = 0
    @ObservationIgnored private var updateSubscription: (any Cancellable)?
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var visionTask: Task<Void, Never>?
    @ObservationIgnored private var detector = HandGestureDetector()
    @ObservationIgnored private var faceDetector = FaceGestureDetector()
    @ObservationIgnored private let handPoseProcessor = HandPoseProcessor()
    @ObservationIgnored private var vision = VisionSnapshot()
    @ObservationIgnored private var isVisionBusy = false
    @ObservationIgnored private var lastVisionTime: TimeInterval = 0
    @ObservationIgnored private var handGestureProgress: Double = 0
    @ObservationIgnored private var lastDebugTime: TimeInterval = 0
    @ObservationIgnored private var lastLayoutTime: TimeInterval = 0
    @ObservationIgnored private var lastPhase: GhostMotion.Phase?
    /// Sepertiga progres terakhir yang sudah berbunyi "tik".
    @ObservationIgnored private var lastTickStep = 0
    @ObservationIgnored private var burst: Entity?
    /// Partikel bergambar efek jurus (terpisah dari semburan aura).
    @ObservationIgnored private var reactionBurst: Entity?
    @ObservationIgnored private var reactionBurstRemovalTime: TimeInterval = 0
    /// Gestur perintah yang sedang berjalan, untuk memilih efek saat berhasil.
    @ObservationIgnored private var commandGesture: GhostGesture?
    /// Pengali kombo terakhir, untuk mendeteksi kombo naik.
    @ObservationIgnored private var lastMultiplier = 1
    /// Arah tiup di layar (+1 kanan), dan arah "kanan layar" di dunia saat efek dimainkan.
    @ObservationIgnored private var blowDirection: Float = 1
    @ObservationIgnored private var screenRightWorld: SIMD3<Float> = [1, 0, 0]
    /// `chipExit` baru diganti sejak sinkron HUD terakhir.
    @ObservationIgnored private var chipExitChanged = false
    @ObservationIgnored private var pulse = PulseScheduler()
    /// Lebar layar dan arah kanan kamera (dunia), diperbarui tiap frame.
    @ObservationIgnored private var viewWidth: CGFloat = 0
    @ObservationIgnored private var burstRemovalTime: TimeInterval = 0

    /// - Parameter startIndex: wujud pertama yang dipanggil (dipilih di Home).
    init(mode: ARMode, startIndex: Int = 0) {
        self.mode = mode
        let index = GhostCatalog.all.indices.contains(startIndex) ? startIndex : 0
        activeIndex = index
        activeGhost = GhostCatalog.all[index]
        spot = Self.startSpot(for: GhostCatalog.all[index])
        super.init()
    }

    // MARK: - Ronde (dibaca SwiftUI)

    /// Gestur yang sedang diminta (tutorial atau ronde); `nil` di luar perintah.
    var expectedGesture: GhostGesture? {
        tutorial?.expectedGesture ?? round?.currentCommand?.gesture
    }

    /// Titik pertama hantu: titik langkah pertama ceritanya.
    private static func startSpot(for ghost: Ghost) -> BodySpot {
        ghost.story.steps.first?.spot ?? .aboveHead
    }

    // MARK: - Lifecycle

    func attach(to arView: ARView) {
        self.arView = arView
        guard mode.isSupported else {
            status = .unsupported
            return
        }

        arView.session.delegate = self
        if mode == .world {
            addCoachingOverlay(to: arView)
        }

        let anchor = mode.makeAnchor()
        let worldAnchor = AnchorEntity(world: matrix_identity_float4x4)
        let ghostRoot = Entity()
        ghostRoot.isEnabled = false
        anchor.addChild(ghostRoot)
        arView.scene.addAnchor(anchor)
        arView.scene.addAnchor(worldAnchor)
        self.anchor = anchor
        self.worldAnchor = worldAnchor
        self.ghostRoot = ghostRoot

        updateSubscription = arView.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in
            self?.update()
        }
        runSession(reset: false)
        loadInitialGhost()
        preloadSounds()
    }

    /// Menghentikan kamera dan melepas semua resource saat layar AR ditutup.
    func detach() {
        updateSubscription?.cancel()
        updateSubscription = nil
        loadTask?.cancel()
        visionTask?.cancel()
        if let arView {
            arView.session.pause()
            arView.session.delegate = nil
            arView.scene.anchors.removeAll()
        }
        coachingOverlay?.removeFromSuperview()
        coachingOverlay = nil
        arView = nil
        anchor = nil
        worldAnchor = nil
        ghostRoot = nil
        ghostModel = nil
        motion = nil
        pendingSwap = nil
        smoke = nil
    }

    func retry() {
        runSession(reset: true)
        if ghostModel == nil {
            loadInitialGhost()
        } else {
            status = .running
        }
    }

    // MARK: - Actions

    /// Tombol "Again!" (atau "Restart" di menu jeda): ronde baru dengan hantu yang sama, tanpa
    /// memulai ulang kamera. Tidak melakukan apa pun selagi ronde berjalan.
    func restartRound() {
        guard roundSummary != nil || hud.pauseReason == .menu, var motion else { return }
        clearRoundState()
        let now = CACurrentMediaTime()
        spot = Self.startSpot(for: activeGhost)
        trackedPosition = nil
        if motion.phase == .hidden { motion.reveal(at: now) }
        self.motion = motion
        startRound(at: now, skipIntro: true)
    }

    /// Tombol "Try <hantu>": menukar hantu lalu memulai rondenya. Model dimuat di background
    /// dan ditukar saat hantu tersembunyi.
    func switchGhost(toID id: String) {
        let index = GhostCatalog.index(ofID: id)
        guard roundSummary != nil, index != activeIndex, var motion else {
            restartRound()
            return
        }
        clearRoundState()
        let now = CACurrentMediaTime()
        if motion.phase != .hidden, motion.beginRelocation(at: now) {
            spawnSmoke(now: now, tint: auraColor)
            SoundManager.shared.play(sound: "sfx_vanish")
        }
        self.motion = motion
        isTransforming = true
        SoundManager.shared.play(.transform)

        let nextGhost = GhostCatalog.all[index]
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let model = try await makeGhostModel(for: nextGhost)
                guard !Task.isCancelled else { return }
                pendingSwap = .loaded(index: index, model: model)
            } catch {
                guard !Task.isCancelled else { return }
                Logger.ar.error("Gagal memuat \(nextGhost.id): \(error.localizedDescription)")
                pendingSwap = .failed
            }
        }
    }

    /// Tombol ⏸, sheet yang terbuka, atau aplikasi ke latar belakang.
    func pauseRound() {
        guard round != nil || tutorial != nil, roundSummary == nil, !isEndingRound, hud.pauseReason != .menu else { return }
        round?.pause(at: CACurrentMediaTime())
        setPause(.menu)
    }

    /// "Resume" di menu jeda: hitung mundur lalu perintah yang sama dengan waktu penuh.
    func resumeRound() {
        guard hud.pauseReason == .menu, var motion else { return }
        let now = CACurrentMediaTime()
        trackingGate = TrackingGate()
        setPause(nil)
        apply(round?.resume(at: now, countdown: true) ?? [], motion: &motion, now: now)
        self.motion = motion
    }

    /// Mengambil foto layar AR (kamera + hantu).
    func snapshot() async -> UIImage? {
        guard let arView else { return nil }
        return await withCheckedContinuation { continuation in
            arView.snapshot(saveToHDR: false) { image in
                continuation.resume(returning: image)
            }
        }
    }

    // MARK: - Per-frame update

    private func update() {
        guard let arView, let anchor, let ghostRoot, ghostModel != nil else { return }
        let now = CACurrentMediaTime()

        if let smoke, now >= smokeRemovalTime {
            smoke.removeFromParent()
            self.smoke = nil
        }
        if let reactionBurst, now >= reactionBurstRemovalTime {
            reactionBurst.removeFromParent()
            self.reactionBurst = nil
        }
        if let burst, now >= burstRemovalTime {
            burst.removeFromParent()
            self.burst = nil
        }

        let targetFound = mode == .face ? isFaceTracked(in: arView) : anchor.isAnchored
        if isTargetFound != targetFound {
            isTargetFound = targetFound
        }

        // Animasi baru dimulai setelah wajah/permukaan ditemukan
        if motion == nil {
            guard targetFound else { return }
            motion = GhostMotion(layout: mode.layout, style: activeGhost.style, startTime: now, tempo: .arcade)
            motion?.reduceMotion = UIAccessibility.isReduceMotionEnabled
            trackedPosition = nil
            ghostRoot.isEnabled = true
        }
        guard var motion else { return }

        if motion.phase == .hidden {
            if isTransforming {
                if let swap = pendingSwap {
                    applySwap(swap, motion: &motion)
                    pendingSwap = nil
                    isTransforming = false
                    motion.reveal(at: now)
                }
            } else if isRelocating, arrivalStart == nil, !relocationPending {
                // Pindah titik selagi tak terlihat, lalu muncul lagi di sana
                spot = spotPicker.next(after: spot)
                trackedPosition = nil
                arrivalStart = now
                motion.reveal(at: now)
            } else if !isRelocating, !isEndingRound, roundSummary == nil {
                // Mis. ronde diulang saat hantu sedang menghilang: munculkan lagi
                motion.reveal(at: now)
            }
        }

        updateRound(motion: &motion, now: now, in: arView)
        motion.anticipation = expectedGesture == nil ? 0 : Float(gestureProgress)

        let pose = motion.update(at: now)
        playPhaseSounds(motion.phase)
        if let placement = placement(for: spot, in: arView) {
            if ghostRoot.parent !== placement.parent {
                ghostRoot.setParent(placement.parent)
            }
            // Squash and stretch: tinggi dikali `stretch`, lebar dibagi √stretch
            let stretch = max(pose.stretch, 0.1)
            let size = max(pose.scale * placement.scale, 0.001)
            ghostRoot.transform = Transform(
                scale: SIMD3(size / sqrt(stretch), size * stretch, size / sqrt(stretch)),
                rotation: placement.rotation * pose.rotation,
                translation: placement.position + placement.rotation.act(pose.position * placement.scale)
            )
            self.placement = placement
        }
        self.motion = motion

        if now - lastHUDTime >= Self.layoutInterval {
            lastHUDTime = now
            syncHUD(now: now)
        }
        if now - lastLayoutTime >= Self.layoutInterval {
            lastLayoutTime = now
            updateScreenLayout(in: arView, ghostVisible: ![.waiting, .hidden].contains(motion.phase))
        }

        if motion.phase != .waiting && motion.phase != .hidden {
            detectHandsIfNeeded(in: arView, at: now)
        }
        detectFaceGestures(in: arView, motion: motion, at: now)
    }

    // MARK: - Ronde

    /// Satu langkah ronde per frame: mulai, jeda karena pelacakan, tiba di titik baru, waktu
    /// perintah, dan akhir ronde.
    private func updateRound(motion: inout GhostMotion, now: TimeInterval, in arView: ARView) {
        // Ronde dimulai setelah hantu pertama kali selesai muncul
        if round == nil, tutorial == nil, roundSummary == nil, !isEndingRound, !isTransforming, motion.phase == .idle {
            startRound(at: now, skipIntro: false)
        }
        guard round != nil || tutorial != nil else { return }

        // Jeda otomatis saat wajah/bidang hilang (diabaikan selama perintah "tutup wajah")
        if hud.pauseReason != .menu, !isEndingRound {
            switch trackingGate.update(tracked: isTargetFound, expected: expectedGesture, at: now) {
            case .pause:
                round?.pause(at: now)
                setPause(.trackingLost)
            case .resume:
                setPause(nil)
                apply(round?.resume(at: now, countdown: false) ?? [], motion: &motion, now: now)
            case .none:
                break
            }
        }

        if var script = tutorial, hud.pauseReason == nil {
            let gesture = script.expectedGesture
            let event = script.update(at: now)
            tutorial = script
            if let event { handleTutorial(event, gesture: gesture, motion: &motion, now: now) }
        }

        // Pindah titik: menyusut begitu hantu selesai bereaksi
        if relocationPending, motion.phase == .idle {
            relocationPending = false
            if motion.beginRelocation(at: now) {
                spawnSmoke(now: now, tint: auraColor)
                SoundManager.shared.play(sound: "sfx_vanish")
            }
        }

        // Tiba di titik baru. Di telapak, tunggu tangan terlihat (paling lama `palmWait`)
        if isRelocating, let arrived = arrivalStart, motion.phase == .idle, round?.phase == .moving {
            let palmVisible = now - vision.time < Self.visionStaleness && !vision.palms.isEmpty
            if spot == .palm, !palmVisible, now - arrived < Self.palmWait {
                if hud.pauseReason == nil { setPause(.needsHand) }
            } else {
                if hud.pauseReason == .needsHand { setPause(nil) }
                isRelocating = false
                arrivalStart = nil
                apply(round?.arrived(at: now, ghostOnScreen: isGhostOnScreen(in: arView)) ?? [], motion: &motion, now: now)
            }
        }

        if var engine = round {
            let events = engine.update(at: now, ghostOnScreen: isGhostOnScreen(in: arView))
            round = engine
            apply(events, motion: &motion, now: now)

            let countdown = engine.countdownRemaining(at: now)
            if let countdown, countdown != lastCountdown {
                SoundManager.shared.play(sound: "sfx_tick")
            }
            lastCountdown = countdown
        }

        // Irama ronde (pengganti lagu): ikut sisa waktu, kombo, dan nyawa
        viewWidth = arView.bounds.width
        let playing: Bool = if let round { RoundPulse.isAudible(round.phase) } else { tutorial != nil }
        let audible = playing && hud.pauseReason == nil && roundSummary == nil && !isEndingRound
        var timeFraction: Double?
        if let round, case .command = round.phase { timeFraction = round.timeRemaining(at: now) }
        let beats = pulse.due(at: now, audible: audible, timeFraction: timeFraction, multiplier: round?.multiplier ?? 1, hearts: round?.hearts ?? RoundRules.hearts)
        for beat in beats {
            SoundManager.shared.playPulse(beat)
        }

        if let snapshot = pendingSnapshot, now >= snapshot.at {
            pendingSnapshot = nil
            finishRound(snapshot.outcome, motion: &motion, now: now)
        }
        if let result = pendingResult, now >= result.at {
            pendingResult = nil
            roundSummary = result.summary
        }
    }

    private func startRound(at now: TimeInterval, skipIntro: Bool) {
        trackingGate = TrackingGate()
        hud = RoundHUDState(isActive: true)
        commandGesture = nil
        lastMultiplier = 1
        pulse = PulseScheduler()
        resetGestures()
        let seed = Self.roundSeed()
        spotPicker = SpotPicker(seed: seed &+ 1)

        if activeIndex == 0, !UserDefaults.standard.bool(forKey: AppSettings.hasSeenRoundTutorial) {
            tutorial = TutorialScript(faceCamera: mode.usesFrontCamera, startTime: now)
            return
        }
        let deck = CommandDeck(
            challenge: activeGhost.challenge,
            signature: activeGhost.signatureGestures,
            faceCamera: mode.usesFrontCamera,
            seed: seed
        )
        round = RoundEngine(challenge: activeGhost.challenge, commands: deck, skipIntro: skipIntro, noMiss: Self.debugNoMiss, startTime: now)
        if !skipIntro { hud.introLine = activeGhost.story.steps.first?.line }
    }

    /// Semua state ronde kembali kosong (sebelum ronde baru atau hantu baru).
    private func clearRoundState() {
        round = nil
        tutorial = nil
        roundSummary = nil
        resultPhoto = nil
        isEndingRound = false
        pendingSnapshot = nil
        pendingResult = nil
        isRelocating = false
        relocationPending = false
        arrivalStart = nil
        hud = RoundHUDState()
        commandGesture = nil
        lastMultiplier = 1
        pulse = PulseScheduler()
        resetGestures()
    }

    /// Menerjemahkan kejadian ronde menjadi animasi, suara, partikel, dan pemicu HUD.
    private func apply(_ events: [RoundEvent], motion: inout GhostMotion, now: TimeInterval) {
        for event in events {
            switch event {
            case .countdownStarted:
                hud.introLine = nil
                lastCountdown = nil
            case let .commandStarted(command):
                commandGesture = command.gesture
                resetGestures()
                commandStartTime = now
                commandDuration = command.duration
            case let .success(points):
                playReaction(commandGesture?.reaction ?? .pose, motion: &motion, now: now)
                hud.successCount += 1
                hud.lastPoints = points
                logReaction(now: now)
            case let .trapPassed(points):
                playReaction(.hmph, motion: &motion, now: now)
                hud.successCount += 1
                hud.lastPoints = points
            case let .miss(reason):
                motion.nudge(at: now)
                SoundManager.shared.play(sound: "sfx_nudge")
                // Bukan ternary: `-emit-localized-strings` Xcode macet (signal 9) pada ternary literal
                if reason == .fooledByTrap { cheer = "Gotcha!" } else { cheer = "Too slow!" }
                hud.missCount += 1
                hud.chipExit = .fade
                chipExitChanged = true
                lastMultiplier = round?.multiplier ?? 1
                resetGestures()
            case .relocate:
                isRelocating = true
                relocationPending = true
                arrivalStart = nil
            case let .finished(outcome):
                endRound(outcome, motion: &motion, now: now)
            }
        }
    }

    /// Jurus mengenai hantu: gerak khas, partikel, suara bernada kombo, seruan, dan pemicu HUD.
    private func playReaction(_ effect: ReactionEffect, motion: inout GhostMotion, now: TimeInterval) {
        let multiplier = round?.multiplier ?? 1
        let comboUp = multiplier > lastMultiplier
        lastMultiplier = multiplier

        if effect == .blow {
            blowDirection = ReactionEffect.blowDirection(
                ghostX: screenLayout?.ghost.midX, faceX: screenLayout?.face?.midX, width: viewWidth, previous: blowDirection
            )
        }
        // Arah layar → ruang pose, seperti pukulan: di kamera depan +X titik muncul bisa tampak ke kiri
        var screenRightInPose: SIMD3<Float>?
        if let arView, let ghostRoot, let parent = ghostRoot.parent, let placement {
            let center = ghostRoot.visualBounds(relativeTo: nil).center
            screenRightWorld = worldDirection(for: CGVector(dx: 1, dy: 0), at: center, in: arView)
            screenRightInPose = placement.rotation.inverse.act(parent.convert(direction: screenRightWorld, from: nil))
        }
        if effect != .punch {
            let direction = ReactionEffect.poseDirection(screenDirection: blowDirection, screenRightInPose: screenRightInPose)
            motion.react(effect, direction: direction, at: now)
            spawnReaction(effect, now: now)
        }
        if effect == .punch || comboUp {
            spawnBurst(finale: false, now: now, scale: comboUp ? 1.5 : 1)
        }

        let rate = RoundRules.comboPitch(streak: round?.streak ?? 0)
        if let sound = effect.sound {
            SoundManager.shared.play(sound: sound, volume: 0.8, rate: rate)
        }
        SoundManager.shared.play(sound: activeGhost.voice.cheer, volume: 0.6, rate: rate)
        if comboUp {
            SoundManager.shared.play(sound: "fx_combo", volume: 0.7)
        }

        cheer = effect.word
        hud.recordReaction(effect, multiplier: multiplier, comboUp: comboUp)
        chipExitChanged = true
    }

    private func handleTutorial(_ event: TutorialScript.Event, gesture: GhostGesture?, motion: inout GhostMotion, now: TimeInterval) {
        switch event {
        case .advanced:
            playReaction(gesture?.reaction ?? .pose, motion: &motion, now: now)
            hud.successCount += 1
            resetGestures()
        case .fooled:
            motion.nudge(at: now)
            SoundManager.shared.play(sound: "sfx_nudge")
            cheer = "Gotcha!"
            hud.missCount += 1
            resetGestures()
        case .finished:
            UserDefaults.standard.set(true, forKey: AppSettings.hasSeenRoundTutorial)
            tutorial = nil
            hud.tutorialLine = nil
            startRound(at: now, skipIntro: true)
        }
    }

    /// Gestur yang diminta selesai (dari tangan, wajah, tepuk, atau pukulan).
    private func handleGestureCompleted() {
        guard var motion else { return }
        let now = CACurrentMediaTime()
        if var script = tutorial {
            let gesture = script.expectedGesture
            let event = script.gestureCompleted(at: now)
            tutorial = script
            if let event { handleTutorial(event, gesture: gesture, motion: &motion, now: now) }
        } else if var engine = round {
            let events = engine.gestureCompleted(at: now)
            round = engine
            apply(events, motion: &motion, now: now)
        }
        self.motion = motion
    }

    /// Kalah: jumpscare (atau hilang dalam asap). Menang: pesta. Foto diambil di puncaknya.
    private func endRound(_ outcome: RoundOutcome, motion: inout GhostMotion, now: TimeInterval) {
        isEndingRound = true
        isRelocating = false
        relocationPending = false
        setPause(nil)
        resetGestures()
        switch outcome {
        case .lost where UserDefaults.standard.bool(forKey: AppSettings.jumpscareEnabled):
            motion.lunge(at: now)
            SoundManager.shared.play(sound: "sfx_appear")
            SoundManager.shared.play(.punch)
            hud.jumpscareCount += 1
            pendingSnapshot = (outcome, now + Self.lungeSnapshotDelay)
        case .lost:
            // Tanpa jumpscare: foto dulu, lalu hantu tertawa dan menghilang dalam asap
            pendingSnapshot = (outcome, now)
        case .won:
            motion.celebrate(at: now)
            spawnBurst(finale: true, now: now)
            SoundManager.shared.play(sound: activeGhost.voice.jingle)
            pendingSnapshot = (outcome, now + Self.winSnapshotDelay)
        }
    }

    /// Menyimpan rekor, XP, dan hadiah, lalu mengambil foto. Layar hasil muncul sesaat kemudian.
    private func finishRound(_ outcome: RoundOutcome, motion: inout GhostMotion, now: TimeInterval) {
        guard let engine = round else { return }
        let defaults = UserDefaults.standard
        var progress = SavedProgress(
            records: SavedProgress.decodeRecords(defaults.string(forKey: AppSettings.ghostRecords) ?? ""),
            xp: defaults.integer(forKey: AppSettings.playerXP)
        )
        let legacy = StoryCompletion.ids(in: defaults.string(forKey: AppSettings.completedStories) ?? "")
        let summary = ProgressRules.finishRound(
            ghostID: activeGhost.id,
            score: engine.score,
            outcome: outcome,
            ids: GhostCatalog.all.map(\.id),
            progress: &progress,
            legacyCompleted: legacy
        )
        defaults.set(progress.encodedRecords(), forKey: AppSettings.ghostRecords)
        defaults.set(progress.xp, forKey: AppSettings.playerXP)
        // Hadiah baru langsung dipakai
        for reward in summary.rewards {
            defaults.set(reward.id, forKey: Self.equippedKey(for: reward.kind))
        }

        let ghost = activeGhost
        let accent = SpookyAccent.for(ghost)
        let frame = CosmeticCatalog.cosmetic(withID: defaults.string(forKey: AppSettings.equippedFrame) ?? "")
        let caption = "\(String(localized: ghost.name)) · \(engine.score)"
        Task { [weak self] in
            guard let self, let snapshot = await snapshot() else { return }
            resultPhoto = PhotoComposer.compose(snapshot, accent: accent, frame: frame, caption: caption)
        }

        // Meleset terakhir membuat hantu meloncat (`.nudging`); `vanish` tetap bisa dari fase itu
        if outcome == .lost, !defaults.bool(forKey: AppSettings.jumpscareEnabled), motion.vanish(at: now) {
            spawnSmoke(now: now, tint: auraColor)
            SoundManager.shared.play(sound: "sfx_vanish")
        }
        pendingResult = (summary, now + Self.resultDelay)
    }

    private func setPause(_ reason: PauseReason?) {
        if hud.pauseReason != reason { hud.pauseReason = reason }
    }

    /// Menyalin state ronde ke HUD, hanya bila berubah (~30×/detik).
    private func syncHUD(now: TimeInterval) {
        var next = hud
        if let engine = round {
            next.isActive = true
            next.score = engine.score
            next.hearts = engine.hearts
            next.multiplier = engine.multiplier
            next.completed = engine.completed
            next.command = engine.currentCommand
            next.timeFraction = engine.timeRemaining(at: now)
            next.countdown = engine.countdownRemaining(at: now)
            next.tutorialLine = nil
        } else if let script = tutorial {
            next.isActive = true
            next.command = script.expectedGesture.map { Command(gesture: $0, isTrap: script.isTrap, duration: 0) }
            next.timeFraction = 1
            next.countdown = nil
            next.tutorialLine = script.line
        } else {
            next.command = nil
            next.countdown = nil
            next.tutorialLine = nil
        }
        next.command = RoundHUDState.commandAfterSync(current: hud.command, next: next.command, exitJustChanged: chipExitChanged)
        chipExitChanged = false
        next.gestureProgress = expectedGesture == nil ? 0 : gestureProgress
        if next != hud { hud = next }
    }

    private func isGhostOnScreen(in arView: ARView) -> Bool {
        ghostScreenPoint(in: arView).map { arView.bounds.contains($0) } ?? false
    }

    /// Warna aura yang dipakai pemain, atau kilau khas hantu.
    private var auraColor: SIMD3<Float> {
        CosmeticCatalog.cosmetic(withID: UserDefaults.standard.string(forKey: AppSettings.equippedAura) ?? "")?.color ?? activeGhost.glow
    }

    private static func equippedKey(for kind: CosmeticKind) -> String {
        switch kind {
        case .title: AppSettings.equippedTitle
        case .frame: AppSettings.equippedFrame
        case .aura: AppSettings.equippedAura
        }
    }

    /// Benih urutan perintah. DEBUG: `-debug.roundSeed <n>` membuat urutan bisa diulang.
    private static func roundSeed() -> UInt64 {
        #if DEBUG
        let seed = UserDefaults.standard.integer(forKey: "debug.roundSeed")
        if seed > 0 { return UInt64(seed) }
        #endif
        return UInt64.random(in: 1...UInt64.max)
    }

    /// DEBUG: `-debug.noMiss YES` supaya ronde bisa diuji sampai perintah terakhir.
    private static var debugNoMiss: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "debug.noMiss")
        #else
        false
        #endif
    }

    /// DEBUG: waktu reaksi perintah yang baru berhasil, untuk menyetel durasi di perangkat.
    private func logReaction(now: TimeInterval) {
        #if DEBUG
        let line = String(format: "react %.2fs / %.2fs", now - commandStartTime, commandDuration)
        let lines = debugText.split(separator: "\n").prefix(3).map(String.init)
        debugText = (lines + [line]).joined(separator: "\n")
        #endif
    }

    /// Bunyi "pop" saat hantu muncul dan bunyi tik saat gestur makin dekat selesai.
    private func playPhaseSounds(_ phase: GhostMotion.Phase) {
        if phase != lastPhase {
            if phase == .rising || phase == .growing {
                SoundManager.shared.play(sound: "sfx_appear")
            }
            lastPhase = phase
        }
        let tickStep = Int(gestureProgress * 3)
        if tickStep > lastTickStep, tickStep < 3 {
            SoundManager.shared.play(sound: "sfx_tick", volume: 0.8)
        }
        lastTickStep = tickStep
    }

    private func preloadSounds() {
        let voices = GhostCatalog.all.flatMap { [$0.voice.cheer, $0.voice.jingle] }
        SoundManager.shared.preload(Self.sharedSounds + voices)
    }

    // MARK: - Titik muncul

    /// Tempat hantu untuk `spot` pada frame ini.
    private func placement(for spot: BodySpot, in arView: ARView) -> Placement? {
        guard let anchor, let worldAnchor else { return nil }
        let faceCamera = mode.usesFrontCamera
        let scale = spot.scale(faceCamera: faceCamera)

        if faceCamera && spot.isOnHead {
            return Placement(
                parent: anchor,
                position: spot.headOffset,
                rotation: simd_quatf(angle: spot.headPitch, axis: [1, 0, 0]),
                scale: scale
            )
        }

        if !faceCamera && spot != .palm {
            // Mode dunia: titik tetap di permukaan, diukur dari arah kamera
            let camera = anchor.convert(position: arView.cameraTransform.translation, from: nil)
            var toward = SIMD3<Float>(camera.x, 0, camera.z)
            toward = simd_length(toward) > 0.001 ? simd_normalize(toward) : [0, 0, 1]
            let right = SIMD3<Float>(toward.z, 0, -toward.x)
            let offset = spot.planeOffset
            let position = right * offset.x + SIMD3(0, offset.y, 0) + toward * offset.z
            return Placement(parent: anchor, position: position, rotation: facing(camera, from: position), scale: scale)
        }

        // Titik yang dilacak di ruang dunia: pundak, dada, telapak
        guard let target = trackedTarget(for: spot, in: arView) else { return placement }
        let position: SIMD3<Float>
        if let previous = trackedPosition {
            position = previous + (target - previous) * Self.trackingLerp
        } else {
            position = target
        }
        trackedPosition = position
        let camera = arView.cameraTransform.translation
        return Placement(parent: worldAnchor, position: position, rotation: facing(camera, from: position), scale: scale)
    }

    /// Posisi dunia (alas hantu) untuk titik yang dilacak.
    private func trackedTarget(for spot: BodySpot, in arView: ARView) -> SIMD3<Float>? {
        guard let anchor else { return nil }
        let camera = arView.cameraTransform.translation
        let now = CACurrentMediaTime()
        let fresh = now - vision.time < Self.visionStaleness
        let palm = fresh ? vision.palms.first : nil

        guard mode == .face else {
            // Mode dunia: telapak di depan kamera, atau titik di permukaan bila tangan tidak terlihat
            let surface = anchor.convert(position: BodySpot.palm.planeOffset, to: nil)
            guard let palm else { return surface }
            let reference = camera + simd_normalize(surface - camera) * 0.4
            return worldPoint(at: palm, depthOf: reference, in: arView) ?? surface
        }

        let face = anchor.position(relativeTo: nil)
        guard let faceScreen = arView.project(face), let above = arView.project(face + [0, 0.1, 0]) else { return nil }
        // Piksel per meter di kedalaman wajah, untuk perkiraan posisi tubuh di layar
        let pixelsPerMeter = max(hypot(above.x - faceScreen.x, above.y - faceScreen.y) / 0.1, 1)
        func estimated(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint {
            CGPoint(x: faceScreen.x + dx * pixelsPerMeter, y: faceScreen.y + dy * pixelsPerMeter)
        }
        let leftShoulder = (fresh ? vision.leftShoulder : nil) ?? estimated(-0.17, 0.22)
        let rightShoulder = (fresh ? vision.rightShoulder : nil) ?? estimated(0.17, 0.22)

        let screenPoint: CGPoint
        var reference = face
        switch spot {
        case let .shoulder(side):
            screenPoint = side == .left ? leftShoulder : rightShoulder
        case .chest:
            screenPoint = CGPoint(
                x: (leftShoulder.x + rightShoulder.x) / 2,
                y: (leftShoulder.y + rightShoulder.y) / 2 + 0.1 * pixelsPerMeter
            )
        default:
            // Telapak sedikit lebih dekat ke kamera daripada wajah
            screenPoint = palm ?? CGPoint(x: rightShoulder.x, y: rightShoulder.y - 0.05 * pixelsPerMeter)
            reference = face + simd_normalize(camera - face) * 0.1
        }
        return worldPoint(at: screenPoint, depthOf: reference, in: arView)
    }

    /// Titik dunia di bawah `screenPoint` pada bidang sejajar layar yang melewati `reference`.
    private func worldPoint(at screenPoint: CGPoint, depthOf reference: SIMD3<Float>, in arView: ARView) -> SIMD3<Float>? {
        guard let ray = arView.ray(through: screenPoint) else { return nil }
        let normal = simd_normalize(reference - arView.cameraTransform.translation)
        let denominator = simd_dot(ray.direction, normal)
        guard abs(denominator) > 0.0001 else { return nil }
        let t = simd_dot(reference - ray.origin, normal) / denominator
        return ray.origin + ray.direction * t
    }

    /// Putaran sumbu Y agar hantu di `position` menghadap `camera` (keduanya di ruang induk yang sama).
    private func facing(_ camera: SIMD3<Float>, from position: SIMD3<Float>) -> simd_quatf {
        simd_quatf(angle: atan2(camera.x - position.x, camera.z - position.z), axis: [0, 1, 0])
    }

    // MARK: - Hand detection

    private func detectHandsIfNeeded(in arView: ARView, at now: TimeInterval) {
        guard !isVisionBusy, now - lastVisionTime >= Self.visionInterval,
              let frame = arView.session.currentFrame else { return }
        let viewSize = arView.bounds.size
        guard viewSize.width > 0, viewSize.height > 0 else { return }

        let interfaceOrientation = arView.window?.windowScene?.effectiveGeometry.interfaceOrientation ?? .portrait
        // Memetakan koordinat gambar kamera ke koordinat view, termasuk rotasi, crop, dan mirror kamera depan
        let imageToView = frame.displayTransform(for: interfaceOrientation, viewportSize: viewSize)
        let orientation = VisionGeometry.imageOrientation(for: interfaceOrientation, frontCamera: mode.usesFrontCamera)
        let pixelBuffer = frame.capturedImage
        let includeBody: Bool = switch spot {
        case .shoulder, .chest: mode == .face
        default: false
        }

        lastVisionTime = now
        isVisionBusy = true
        visionTask = Task { [weak self, handPoseProcessor] in
            let result = await handPoseProcessor.detect(in: pixelBuffer, orientation: orientation, includeBody: includeBody)
            guard let self else { return }
            isVisionBusy = false
            guard !Task.isCancelled else { return }
            let toView = { (point: CGPoint) in point.applying(imageToView) }
            handleVision(result, toView: toView, viewSize: viewSize)
        }
    }

    /// `toView` memetakan titik gambar mentah ke view ternormalisasi (0...1).
    private func handleVision(_ result: VisionFrame, toView: (CGPoint) -> CGPoint, viewSize: CGSize) {
        guard let arView, let motion else { return }
        let now = CACurrentMediaTime()
        let toPoints = { (p: CGPoint) in CGPoint(x: p.x * viewSize.width, y: p.y * viewSize.height) }
        let hands = result.hands.map { HandSample(palm: toView($0.palm), shape: $0.shape) }

        // Bahu diurutkan menurut posisi layar, bukan label Vision (kamera depan dicerminkan)
        let shoulders = [result.body?.leftShoulder, result.body?.rightShoulder]
            .compactMap { $0.map { toPoints(toView($0)) } }
            .sorted { $0.x < $1.x }
        vision = VisionSnapshot(
            palms: hands.map { toPoints($0.palm) },
            leftShoulder: shoulders.count == 2 ? shoulders[0] : nil,
            rightShoulder: shoulders.count == 2 ? shoulders[1] : nil,
            time: now
        )

        // Gestur dibaca saat hantu diam atau sedang bereaksi singkat (perintah sudah berjalan)
        guard motion.phase.acceptsGestures else {
            if detector.hasState { resetGestures() }
            return
        }

        let normalized = { (point: CGPoint) in CGPoint(x: point.x / viewSize.width, y: point.y / viewSize.height) }
        let ghostPoint = ghostScreenPoint(in: arView).map(normalized)
        let facePoint = mode == .face && isTargetFound ? anchor.flatMap { arView.project($0.position(relativeTo: nil)) }.map(normalized) : nil
        let expected = expectedGesture
        let result = detector.process(
            hands: hands,
            ghostPoint: ghostPoint,
            facePoint: facePoint,
            expected: expected?.isHandGesture == true ? expected : nil,
            canPunch: expected == .punch && motion.canPunch(at: now),
            canClap: expected == .clap,
            at: now
        )

        #if DEBUG
        let point = result.handPoint.map(toPoints)
        if handPoint != point {
            handPoint = point
        }
        if now - lastDebugTime > 0.2 {
            lastDebugTime = now
            let shapes = hands.map { "\($0.shape)" }.joined(separator: ",")
            debugText = "hands: \(shapes.isEmpty ? "-" : shapes)" + (debugText.split(separator: "\n").dropFirst().first.map { "\n" + $0 } ?? "")
        }
        #endif
        handGestureProgress = expected == .clap ? result.clapProgress : result.gestureProgress
        updateGestureProgress()

        if result.didClap {
            if expected == .clap { handleGestureCompleted() }
        } else if let direction = result.punchDirection {
            punch(screenDirection: CGVector(dx: direction.dx * viewSize.width, dy: direction.dy * viewSize.height))
        } else if result.didComplete, expected != nil {
            handleGestureCompleted()
        }
    }

    // MARK: - Face gestures

    private func detectFaceGestures(in arView: ARView, motion: GhostMotion, at now: TimeInterval) {
        guard motion.phase.acceptsGestures, let expected = expectedGesture, expected.requiresFace || expected == .holdStill else {
            faceDetector.reset()
            return
        }
        let signals = mode == .face ? arView.session.currentFrame.flatMap(faceSignals(in:)) : nil
        let handsVisible = now - vision.time < Self.visionStaleness && !vision.palms.isEmpty
        let result = faceDetector.process(signals, handsVisible: handsVisible, expected: expected, at: now)

        #if DEBUG
        if let signals, now - lastDebugTime > 0.2 {
            lastDebugTime = now
            let firstLine = debugText.split(separator: "\n").first.map(String.init) ?? "hands: -"
            debugText = firstLine + "\n" + String(
                format: "smile %.2f jaw %.2f brow %.2f puff %.2f tongue %.2f kiss %.2f blink %.2f/%.2f\npitch %.0f° yaw %.0f° roll %.0f°",
                signals.smile, signals.jawOpen, signals.browInnerUp, signals.cheekPuff, signals.tongueOut,
                signals.mouthPucker, signals.blinkLeft, signals.blinkRight,
                signals.pitch * 180 / .pi, signals.yaw * 180 / .pi, signals.roll * 180 / .pi
            )
        }
        #endif

        if result.didComplete {
            handleGestureCompleted()
        } else if result.progress != gestureProgress {
            gestureProgress = result.progress
        }
    }

    /// Ekspresi dan arah kepala dari anchor wajah. Sudut diukur terhadap gravitasi, jadi tidak
    /// bergantung pada orientasi ponsel.
    private func faceSignals(in frame: ARFrame) -> FaceSignals? {
        guard let face = frame.anchors.lazy.compactMap({ $0 as? ARFaceAnchor }).first, face.isTracked else { return nil }
        let shapes = face.blendShapes
        func value(_ key: ARFaceAnchor.BlendShapeLocation) -> Float { shapes[key]?.floatValue ?? 0 }
        let forward = simd_normalize(SIMD3(face.transform.columns.2.x, face.transform.columns.2.y, face.transform.columns.2.z))
        let side = simd_normalize(SIMD3(face.transform.columns.0.x, face.transform.columns.0.y, face.transform.columns.0.z))
        return FaceSignals(
            smile: (value(.mouthSmileLeft) + value(.mouthSmileRight)) / 2,
            jawOpen: value(.jawOpen),
            browInnerUp: value(.browInnerUp),
            cheekPuff: value(.cheekPuff),
            tongueOut: value(.tongueOut),
            mouthPucker: value(.mouthPucker),
            blinkLeft: value(.eyeBlinkLeft),
            blinkRight: value(.eyeBlinkRight),
            pitch: asin(min(max(forward.y, -1), 1)),
            yaw: atan2(forward.x, forward.z),
            roll: asin(min(max(side.y, -1), 1))
        )
    }

    private func updateGestureProgress() {
        let progress = expectedGesture?.isHandGesture == true ? handGestureProgress : gestureProgress
        if gestureProgress != progress { gestureProgress = progress }
    }

    private func resetGestures() {
        detector.reset()
        faceDetector.reset()
        handGestureProgress = 0
        if handPoint != nil { handPoint = nil }
        gestureProgress = 0
    }

    // MARK: - Punch

    /// Memukul hantu ke arah `screenDirection` (satuan point layar, sumbu y ke bawah).
    private func punch(screenDirection: CGVector) {
        guard let arView, let ghostRoot, let parent = ghostRoot.parent, let placement, var motion else { return }
        let center = ghostRoot.visualBounds(relativeTo: nil).center
        let worldDirection = worldDirection(for: screenDirection, at: center, in: arView)
        // Arah pukulan di ruang pose: ruang induk tanpa putaran titik muncul
        let direction = placement.rotation.inverse.act(parent.convert(direction: worldDirection, from: nil))

        guard motion.punch(direction: direction, at: CACurrentMediaTime()) else { return }
        self.motion = motion
        detector.reset()
        SoundManager.shared.play(.punch)
        punchCount += 1
        handleGestureCompleted()
    }

    /// Mengubah arah di layar menjadi arah dunia pada bidang yang sejajar layar dan melewati `point`.
    /// Proyeksi ini tetap benar untuk kamera depan (mirror) maupun belakang, di orientasi apa pun.
    private func worldDirection(for screenDirection: CGVector, at point: SIMD3<Float>, in arView: ARView) -> SIMD3<Float> {
        let camera = arView.cameraTransform
        if let origin = arView.project(point),
           let ray = arView.ray(through: CGPoint(x: origin.x + screenDirection.dx, y: origin.y + screenDirection.dy)) {
            let normal = simd_normalize(point - camera.translation)
            let denominator = simd_dot(ray.direction, normal)
            if abs(denominator) > 0.0001 {
                let t = simd_dot(point - ray.origin, normal) / denominator
                let hit = ray.origin + ray.direction * t
                if simd_length(hit - point) > 0.0001 {
                    return simd_normalize(hit - point)
                }
            }
        }
        // Cadangan: pakai sumbu kanan/atas kamera
        let right = camera.rotation.act([1, 0, 0])
        let up = camera.rotation.act([0, 1, 0])
        return right * Float(screenDirection.dx) - up * Float(screenDirection.dy)
    }

    // MARK: - Ghost model

    private func loadInitialGhost() {
        status = .loading
        let ghost = GhostCatalog.all[activeIndex]
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let model = try await makeGhostModel(for: ghost)
                guard !Task.isCancelled else { return }
                install(model)
                status = .running
            } catch {
                Logger.ar.error("Gagal memuat \(ghost.id): \(error.localizedDescription)")
                status = .failed
            }
        }
    }

    /// Memuat model lalu menormalkan ukurannya. Tiap file USDZ punya satuan berbeda,
    /// jadi semua model dimuatkan ke kotak yang sama (`GhostSizing`) dengan pivot di tengah-bawah.
    private func makeGhostModel(for ghost: Ghost) async throws -> Entity {
        let model = try await Entity(named: ghost.id)
        let container = Entity()
        container.addChild(model)

        let bounds = model.visualBounds(relativeTo: container)
        let factor = GhostSizing.scale(forExtents: bounds.extents, height: mode.ghostHeight)
        model.scale *= factor
        model.position = -SIMD3(bounds.center.x, bounds.min.y, bounds.center.z) * factor

        if let animation = model.availableAnimations.first {
            model.playAnimation(animation.repeat())
        }
        return container
    }

    private func install(_ model: Entity) {
        guard let ghostRoot else { return }
        ghostModel?.removeFromParent()
        ghostRoot.addChild(model)
        ghostModel = model
    }

    /// Memasang wujud baru selagi hantu tersembunyi; rondenya dimulai saat ia selesai muncul.
    private func applySwap(_ swap: PendingSwap, motion: inout GhostMotion) {
        switch swap {
        case let .loaded(index, model):
            install(model)
            activeIndex = index
            activeGhost = GhostCatalog.all[index]
            motion.style = activeGhost.style
        case .failed:
            // Tetap memakai wujud lama, tetapi ceritanya diulang
            break
        }
        clearRoundState()
        spot = Self.startSpot(for: activeGhost)
        trackedPosition = nil
    }

    /// Asap di posisi hantu saat ini (sebelum menghilang). Merah darah untuk ganti wujud,
    /// warna kilau hantu untuk pindah titik.
    private func spawnSmoke(now: TimeInterval, tint: SIMD3<Float> = [0.8, 0, 0]) {
        guard let worldAnchor, let ghostRoot else { return }
        smoke?.removeFromParent()

        let sizeFactor: Float = mode == .world ? 3 : 1
        var particles = ParticleEmitterComponent()
        particles.emitterShape = .sphere
        particles.emitterShapeSize = SIMD3(repeating: 0.03 * sizeFactor)
        particles.mainEmitter.birthRate = 300
        particles.mainEmitter.lifeSpan = 1.5
        particles.mainEmitter.size = 0.01 * sizeFactor
        particles.mainEmitter.sizeVariation = 0.04 * sizeFactor
        particles.mainEmitter.color = .evolving(
            start: .single(.init(red: CGFloat(tint.x), green: CGFloat(tint.y), blue: CGFloat(tint.z), alpha: 0.8)),
            end: .single(.init(red: CGFloat(tint.x * 0.4), green: CGFloat(tint.y * 0.4), blue: CGFloat(tint.z * 0.4), alpha: 0.0))
        )
        particles.mainEmitter.isLightingEnabled = false

        let smoke = Entity()
        smoke.components.set(particles)
        worldAnchor.addChild(smoke)
        smoke.setPosition(ghostRoot.visualBounds(relativeTo: nil).center, relativeTo: nil)
        self.smoke = smoke
        smokeRemovalTime = now + Self.smokeLifetime
    }

    /// Ledakan kilau berwarna khas hantu saat gestur berhasil; kembang api besar di akhir cerita.
    private func spawnBurst(finale: Bool, now: TimeInterval, scale: Float = 1) {
        guard let worldAnchor, let ghostRoot else { return }
        burst?.removeFromParent()

        let sizeFactor: Float = mode == .world ? 2.5 : 1
        let glow = auraColor
        var particles = ParticleEmitterComponent()
        particles.emitterShape = .sphere
        particles.birthLocation = .surface
        particles.birthDirection = .normal
        particles.emitterShapeSize = SIMD3(repeating: 0.02 * sizeFactor)
        particles.speed = (finale ? 0.6 : 0.35) * sizeFactor
        particles.speedVariation = 0.15 * sizeFactor
        particles.isEmitting = false
        particles.burstCount = Int(Float(finale ? 400 : 140) * scale)
        particles.mainEmitter.birthRate = 0
        particles.mainEmitter.lifeSpan = finale ? 1.6 : 1.0
        particles.mainEmitter.size = 0.006 * sizeFactor
        particles.mainEmitter.sizeVariation = 0.004 * sizeFactor
        particles.mainEmitter.acceleration = [0, -0.4 * sizeFactor, 0]
        particles.mainEmitter.dampingFactor = 2
        particles.mainEmitter.isLightingEnabled = false
        particles.mainEmitter.color = .evolving(
            start: .single(.init(red: CGFloat(glow.x), green: CGFloat(glow.y), blue: CGFloat(glow.z), alpha: 1)),
            end: .single(.init(red: 1, green: 1, blue: 1, alpha: 0))
        )
        particles.burst()

        let burst = Entity()
        burst.components.set(particles)
        worldAnchor.addChild(burst)
        burst.setPosition(ghostRoot.visualBounds(relativeTo: nil).center, relativeTo: nil)
        self.burst = burst
        burstRemovalTime = now + 2.5
    }

    /// Partikel bergambar khas efek jurus (hati, bintang, kristal es, ...).
    private func spawnReaction(_ effect: ReactionEffect, now: TimeInterval) {
        guard let particle = effect.particle, let worldAnchor, let ghostRoot else { return }
        reactionBurst?.removeFromParent()

        let sizeFactor: Float = mode == .world ? 2.5 : 1
        let bounds = ghostRoot.visualBounds(relativeTo: nil)
        var particles = ParticleEmitterComponent()
        particles.isEmitting = false
        particles.burstCount = particle.count
        particles.mainEmitter.birthRate = 0
        particles.mainEmitter.isLightingEnabled = false
        particles.mainEmitter.dampingFactor = 2
        particles.emitterShape = .sphere
        particles.emitterShapeSize = SIMD3(repeating: 0.03 * sizeFactor)
        particles.birthLocation = .surface

        if let symbol = particle.symbol, let texture = ReactionParticles.texture(for: symbol) {
            // Emoji tetap berwarna aslinya, hanya memudar
            particles.mainEmitter.image = texture
            particles.mainEmitter.blendMode = .alpha
            particles.mainEmitter.size = 0.018 * sizeFactor
            particles.mainEmitter.sizeVariation = 0.006 * sizeFactor
            particles.mainEmitter.color = .evolving(start: .single(.white), end: .single(.white.withAlphaComponent(0)))
        } else {
            let tint = UIColor(red: CGFloat(particle.color.x), green: CGFloat(particle.color.y), blue: CGFloat(particle.color.z), alpha: 1)
            particles.mainEmitter.size = 0.005 * sizeFactor
            particles.mainEmitter.color = .evolving(start: .single(tint), end: .single(tint.withAlphaComponent(0)))
        }

        var origin = bounds.center
        switch particle.spread {
        case .rise:
            particles.birthDirection = .world
            particles.emissionDirection = [0, 1, 0]
            particles.speed = 0.08 * sizeFactor
            particles.mainEmitter.spreadingAngle = 0.6
            particles.mainEmitter.acceleration = [0, 0.15 * sizeFactor, 0]
            particles.mainEmitter.lifeSpan = 1.0
        case .sideways:
            particles.birthDirection = .world
            particles.emissionDirection = screenRightWorld * blowDirection
            particles.speed = 0.45 * sizeFactor
            particles.speedVariation = 0.15 * sizeFactor
            particles.mainEmitter.spreadingAngle = 0.5
            particles.mainEmitter.lifeSpan = 0.7
        case .ring:
            particles.birthDirection = .normal
            particles.speed = 0.8 * sizeFactor
            particles.mainEmitter.dampingFactor = 5
            particles.mainEmitter.lifeSpan = 0.4
        case .orbit:
            // Bintang berkelip berputar di atas kepala
            origin.y = bounds.max.y
            particles.birthDirection = .normal
            particles.speed = 0.04 * sizeFactor
            particles.mainEmitter.angularSpeed = 6
            particles.mainEmitter.lifeSpan = 0.9
        case .splash:
            // Mendatar ke dua sisi: lahir di cincin tegak lurus sumbu atas, sedikit jatuh
            particles.emitterShape = .torus
            particles.birthDirection = .normal
            particles.speed = 0.4 * sizeFactor
            particles.speedVariation = 0.1 * sizeFactor
            particles.mainEmitter.acceleration = [0, -0.4 * sizeFactor, 0]
            particles.mainEmitter.lifeSpan = 0.6
        case .burst:
            particles.birthDirection = .normal
            particles.speed = 0.3 * sizeFactor
            particles.speedVariation = 0.1 * sizeFactor
            particles.mainEmitter.acceleration = [0, -0.3 * sizeFactor, 0]
            particles.mainEmitter.lifeSpan = 0.8
        }
        particles.burst()

        let entity = Entity()
        entity.components.set(particles)
        worldAnchor.addChild(entity)
        entity.setPosition(origin, relativeTo: nil)
        reactionBurst = entity
        reactionBurstRemovalTime = now + 1.5
    }

    // MARK: - Helpers

    private func runSession(reset: Bool) {
        guard let arView, mode.isSupported else { return }
        let options: ARSession.RunOptions = reset ? [.resetTracking, .removeExistingAnchors] : []
        arView.session.run(mode.makeConfiguration(), options: options)
        if reset {
            // Hantu akan muncul lagi dari awal setelah target ditemukan
            motion = nil
            ghostRoot?.isEnabled = false
            // Ganti hantu yang terputus dibatalkan
            loadTask?.cancel()
            pendingSwap = nil
            isTransforming = false
            resetGestures()
            // Ronde yang sedang berjalan dijeda; hantu muncul lagi di titiknya
            pauseRound()
            relocationPending = false
            if isRelocating { arrivalStart = CACurrentMediaTime() }
        }
    }

    private func addCoachingOverlay(to arView: ARView) {
        let overlay = ARCoachingOverlayView()
        overlay.session = arView.session
        overlay.goal = .horizontalPlane
        overlay.activatesAutomatically = true
        overlay.frame = arView.bounds
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        arView.addSubview(overlay)
        coachingOverlay = overlay
    }

    private func isFaceTracked(in arView: ARView) -> Bool {
        arView.session.currentFrame?.anchors.contains { ($0 as? ARFaceAnchor)?.isTracked == true } ?? false
    }

    // MARK: - Kotak di layar

    private func updateScreenLayout(in arView: ARView, ghostVisible: Bool) {
        var layout: ScreenLayout?
        if ghostVisible, let placement, let ghost = ghostScreenRect(placement, in: arView), arView.bounds.intersects(ghost) {
            layout = ScreenLayout(ghost: ghost, face: faceScreenRect(in: arView))
        }
        // Dihaluskan supaya gelembung tidak ikut bergetar bersama pelacakan
        if var next = layout, let previous = screenLayout {
            next.ghost = previous.ghost.lerp(to: next.ghost, 0.4)
            if let face = next.face, let old = previous.face { next.face = old.lerp(to: face, 0.4) }
            layout = next
        }
        // Perubahan di bawah setengah point tidak perlu menggambar ulang SwiftUI
        if let layout, let previous = screenLayout, layout.isClose(to: previous) { return }
        if screenLayout != layout { screenLayout = layout }
    }

    /// Kotak hantu di titiknya (tanpa gerak khas), dari alas sampai puncak kepala hantu.
    private func ghostScreenRect(_ placement: Placement, in arView: ARView) -> CGRect? {
        let base = placement.parent.convert(position: placement.position, to: nil)
        let up = (placement.parent.orientation(relativeTo: nil) * placement.rotation).act([0, 1, 0])
        let height = mode.ghostHeight * placement.scale
        guard let bottom = arView.project(base), let top = arView.project(base + up * height) else { return nil }
        let pixels = hypot(top.x - bottom.x, top.y - bottom.y)
        // Penyihir terbang memutar jauh ke samping
        let width = pixels * (activeGhost.style == .orbit ? 2.2 : 1.1)
        let midX = (top.x + bottom.x) / 2
        return CGRect(x: midX - width / 2, y: min(top.y, bottom.y), width: width, height: max(abs(top.y - bottom.y), 1))
    }

    /// Kotak kepala pengguna di layar, dari rambut sampai dagu.
    private func faceScreenRect(in arView: ARView) -> CGRect? {
        guard mode == .face, isTargetFound, let anchor else { return nil }
        let face = anchor.position(relativeTo: nil)
        let side = arView.cameraTransform.rotation.act([1, 0, 0])
        guard let center = arView.project(face), let edge = arView.project(face + side * 0.1) else { return nil }
        // Piksel untuk 10 cm di kedalaman wajah; kepala sekitar 18 × 28 cm
        let r = hypot(edge.x - center.x, edge.y - center.y)
        return CGRect(x: center.x - 0.95 * r, y: center.y - 1.6 * r, width: 1.9 * r, height: 2.9 * r)
    }

    private func ghostScreenPoint(in arView: ARView) -> CGPoint? {
        guard let ghostRoot else { return nil }
        return arView.project(ghostRoot.visualBounds(relativeTo: nil).center)
    }
}

// MARK: - ARSessionDelegate

extension GhostARModel: ARSessionDelegate {
    func session(_ session: ARSession, didFailWithError error: any Error) {
        Logger.ar.error("Sesi AR gagal: \(error.localizedDescription)")
        status = .failed
    }

    func sessionWasInterrupted(_ session: ARSession) {
        pauseRound()
        status = .interrupted
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        retry()
    }
}

private extension Entity {
    func isDescendant(of ancestor: Entity) -> Bool {
        var current: Entity? = self
        while let entity = current {
            if entity === ancestor { return true }
            current = entity.parent
        }
        return false
    }
}

private extension CGRect {
    func lerp(to other: CGRect, _ t: CGFloat) -> CGRect {
        CGRect(
            x: minX + (other.minX - minX) * t,
            y: minY + (other.minY - minY) * t,
            width: width + (other.width - width) * t,
            height: height + (other.height - height) * t
        )
    }

    /// Selisih terbesar antar-tepi, dalam point.
    func distance(to other: CGRect) -> CGFloat {
        max(abs(minX - other.minX), abs(minY - other.minY), abs(maxX - other.maxX), abs(maxY - other.maxY))
    }
}
