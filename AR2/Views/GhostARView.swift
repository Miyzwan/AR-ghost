//
//  GhostARView.swift
//  AR2
//

import SwiftUI

struct GhostARView: View {
    @Binding var isARActive: Bool
    @State private var model: GhostARModel
    @State private var capturedPhoto: CapturedPhoto?
    @State private var isCapturing = false
    @State private var flashOpacity = 0.0
    @State private var showSettings = false
    @State private var isCheerVisible = false
    @State private var confettiStart: Date?
    /// Banner "COMBO xN!" yang sedang tampil.
    @State private var comboBanner: Int?
    /// Pemicu tiap ketukan getaran efek (beberapa ketukan per efek).
    @State private var hapticTap = 0
    @State private var hudShake = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppSettings.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(AppSettings.selectedGhost) private var selectedGhostID = GhostCatalog.all[0].id

    private var accent: SpookyAccent { .for(model.activeGhost) }
    private var hud: RoundHUDState { model.hud }

    /// - Parameter ghost: hantu (level) yang dipilih di Home.
    init(isARActive: Binding<Bool>, ghost: Ghost) {
        _isARActive = isARActive
        _model = State(initialValue: GhostARModel(mode: .preferred, startIndex: GhostCatalog.index(ofID: ghost.id)))
    }

    var body: some View {
        ZStack {
            // Kamera AR dan 3D objek
            ARViewContainer(model: model)
                .ignoresSafeArea()

            SpookyVignetteView(accent: accent)

            if hud.isActive, hud.hearts == 1, model.roundSummary == nil {
                DangerVignette()
                    .transition(.opacity)
            }

            // Kalimat pembuka atau tutorial di dekat hantu, tidak menutupi hantu maupun wajah
            if let line = bubbleLine {
                StoryBubbleLayer(model: model, key: "\(model.activeGhost.id)-\(String(localized: line))") {
                    GhostLineView(ghost: model.activeGhost, line: line)
                }
                .transition(.opacity)
            }

            // Seruan setelah perintah berhasil atau meleset, di atas hantu
            if isCheerVisible, let cheer = model.cheer {
                CheerLayer(model: model, text: cheer, points: hud.chipExit == .fade ? nil : hud.lastPoints)
                    .id(cheerTrigger)
                    .transition(.scale(scale: 0.2).combined(with: .opacity))
            }

            if let confettiStart {
                ConfettiView(start: confettiStart)
                    .ignoresSafeArea()
            }

            statusOverlay

            if let comboBanner {
                ComboBanner(multiplier: comboBanner)
                    .padding(.top, 76)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .allowsHitTesting(false)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }

            if let countdown = hud.countdown, !hud.isPaused, model.roundSummary == nil {
                CountdownView(value: countdown)
                    .allowsHitTesting(false)
            }

            VStack(spacing: 16) {
                topBar

                if let reason = hud.pauseReason, reason != .menu {
                    RoundNoticeCard(reason: reason, worldMode: model.mode == .world)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                Spacer()

                if model.showGhostInfo {
                    GhostInfoCard(ghost: model.activeGhost)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if let command = visibleCommand {
                    // Di bawah, supaya tidak menutupi wajah
                    CommandChip(command: command, timeFraction: hud.timeFraction, progress: hud.gestureProgress, showsTimer: hud.tutorialLine == nil)
                        .id("\(hud.completed)-\(command.gesture.rawValue)-\(command.isTrap)")
                        .transition(.asymmetric(insertion: .scale(scale: 0.6).combined(with: .opacity), removal: .chipExit(hud.chipExit)))
                }

                controls
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            // Guncangan kecil HUD untuk jurus keras; kamera tidak ikut bergoyang
            .keyframeAnimator(initialValue: CGFloat.zero, trigger: hudShake) { content, x in
                content.offset(x: x)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(6, duration: 0.04)
                    CubicKeyframe(-6, duration: 0.04)
                    CubicKeyframe(3, duration: 0.035)
                    CubicKeyframe(0, duration: 0.035)
                }
            }

            if hud.pauseReason == .menu {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                    .transition(.opacity)
                PauseMenuView(
                    onResume: { model.resumeRound() },
                    onRestart: { model.restartRound() },
                    onQuit: { isARActive = false }
                )
                .transition(.scale.combined(with: .opacity))
            }

            if let summary = model.roundSummary {
                RoundResultView(
                    summary: summary,
                    ghost: model.activeGhost,
                    photo: model.resultPhoto,
                    onAgain: { model.restartRound() },
                    onTry: { id in
                        selectedGhostID = id
                        model.switchGhost(toID: id)
                    },
                    onHome: { isARActive = false }
                )
                .transition(.opacity)
            }

            // Kilatan putih saat mengambil foto
            Color.white
                .ignoresSafeArea()
                .opacity(flashOpacity)
                .allowsHitTesting(false)
        }
        .environment(\.spookyAccent, accent)
        .animation(.spring(), value: model.showGhostInfo)
        .animation(.spring(duration: 0.3), value: hud.command)
        .animation(.spring(duration: 0.35), value: hud.countdown)
        .animation(.spring(), value: hud.pauseReason)
        .animation(.easeInOut(duration: 0.35), value: model.roundSummary == nil)
        .animation(.easeInOut(duration: 0.3), value: hud.hearts)
        .animation(.easeInOut(duration: 0.6), value: accent)
        .sensoryFeedback(trigger: model.punchCount) { _, _ in
            hapticsEnabled ? .impact(weight: .heavy) : nil
        }
        .sensoryFeedback(trigger: hapticTap) { _, _ in
            guard hapticsEnabled, let effect = hud.lastReaction else { return nil }
            let weight: SensoryFeedback.Weight = switch effect.haptic.weight {
            case .light: .light
            case .medium: .medium
            case .heavy: .heavy
            }
            return .impact(weight: weight, intensity: hud.hapticIntensity)
        }
        // Getaran khas efek: beberapa ketukan berjarak 0,08 dtk
        .task(id: hud.reactionCount) {
            guard hud.reactionCount > 0, let effect = hud.lastReaction else { return }
            if !reduceMotion, [.bonk, .highFive, .punch].contains(effect) { hudShake += 1 }
            for tap in 0..<effect.haptic.taps {
                if tap > 0 { try? await Task.sleep(for: .seconds(0.08)) }
                hapticTap += 1
            }
        }
        .task(id: hud.comboUpCount) {
            guard hud.comboUpCount > 0 else { return }
            withAnimation(.spring(duration: 0.35, bounce: 0.5)) { comboBanner = hud.multiplier }
            try? await Task.sleep(for: .seconds(0.7))
            withAnimation(.easeIn(duration: 0.2)) { comboBanner = nil }
        }

        .sensoryFeedback(trigger: hud.missCount) { _, _ in
            hapticsEnabled ? .error : nil
        }
        .sensoryFeedback(trigger: hud.jumpscareCount) { _, _ in
            hapticsEnabled ? .impact(weight: .heavy, intensity: 1) : nil
        }
        .task(id: cheerTrigger) {
            guard cheerTrigger > 0 else { return }
            withAnimation(.spring(duration: 0.35, bounce: 0.6)) { isCheerVisible = true }
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(.easeIn(duration: 0.2)) { isCheerVisible = false }
        }
        .task(id: model.roundSummary?.outcome) {
            guard model.roundSummary?.outcome == .won, !reduceMotion else { return }
            confettiStart = .now
            try? await Task.sleep(for: .seconds(4))
            confettiStart = nil
        }
        // Lagu Home memudar selama di AR; irama ronde yang menggantikannya
        .onAppear { SoundManager.shared.setMusicSuppressed(true) }
        .onDisappear { SoundManager.shared.setMusicSuppressed(false) }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.pauseRound() }
        }
        .onChange(of: showSettings) { _, shown in
            if shown { model.pauseRound() }
        }
        .onChange(of: capturedPhoto?.id) { _, id in
            if id != nil { model.pauseRound() }
        }
        .sheet(item: $capturedPhoto) { photo in
            PhotoPreviewView(photo: photo)
                .environment(\.spookyAccent, accent)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
    }

    private func capturePhoto() async {
        guard !isCapturing else { return }
        isCapturing = true
        defer { isCapturing = false }

        SoundManager.shared.playShutter()
        guard let snapshot = await model.snapshot() else { return }

        flashOpacity = 0.9
        withAnimation(.easeOut(duration: 0.4)) {
            flashOpacity = 0
        }
        capturedPhoto = CapturedPhoto(image: PhotoComposer.compose(snapshot, accent: accent))
    }

    /// Seruan meletup tiap perintah berhasil atau meleset.
    private var cheerTrigger: Int { hud.successCount + hud.missCount }

    /// Kalimat tutorial atau pembuka; tidak tampil saat info hantu atau layar hasil terbuka.
    private var bubbleLine: LocalizedStringResource? {
        guard model.status == .running, !model.showGhostInfo, model.roundSummary == nil else { return nil }
        return hud.tutorialLine ?? hud.introLine
    }

    /// Chip perintah tetap terlihat saat menunggu telapak, tetapi tidak saat jeda lainnya.
    private var visibleCommand: Command? {
        guard model.roundSummary == nil, hud.pauseReason == nil || hud.pauseReason == .needsHand else { return nil }
        return hud.command
    }

    // --- Bar atas: keluar dan pengaturan ---
    private var topBar: some View {
        HStack {
            Button {
                isARActive = false
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(SpookyIconButtonStyle(size: 46))
            .accessibilityLabel(Text("BACK TO THE REAL WORLD"))

            Spacer()

            if hud.isActive, hud.tutorialLine == nil, model.roundSummary == nil {
                RoundStatusBar(hud: hud, showsPointsPop: model.screenLayout == nil)
                    .transition(.opacity)
                Spacer()
                Button {
                    model.pauseRound()
                } label: {
                    Image(systemName: "pause.fill")
                }
                .buttonStyle(SpookyIconButtonStyle(size: 46))
                .accessibilityLabel(Text("Pause"))
            }

            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
            }
            .buttonStyle(SpookyIconButtonStyle(size: 46))
            .accessibilityLabel(Text("Settings"))
        }
    }

    // --- Tombol bawah: info dan shutter. Hantu hanya bisa disentuh lewat gestur tangan. ---
    private var controls: some View {
        GlassEffectContainer(spacing: 28) {
            HStack(spacing: 28) {
                Button {
                    model.showGhostInfo.toggle()
                } label: {
                    Image(systemName: model.showGhostInfo ? "xmark" : "questionmark")
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(SpookyIconButtonStyle(size: 58))
                // Kartu info menutupi chip perintah, jadi hanya bisa dibuka di luar ronde
                .disabled(hud.isActive && model.roundSummary == nil)
                .accessibilityLabel(Text("Ghost info"))

                Button {
                    Task { await capturePhoto() }
                } label: {
                    Image(systemName: "camera.fill")
                }
                .buttonStyle(ShutterButtonStyle())
                .disabled(model.status != .running || isCapturing)
                .accessibilityLabel(Text("Take a photo"))

                // Penyeimbang agar shutter tetap di tengah layar
                Color.clear
                    .frame(width: 58, height: 58)
                    .accessibilityHidden(true)
            }
        }
    }

    // --- Status sesi AR ---
    @ViewBuilder
    private var statusOverlay: some View {
        switch model.status {
        case .loading:
            StatusCard {
                ProgressView().tint(accent.color)
                Text("Summoning the ghost…")
            }
        case .unsupported:
            StatusCard {
                Image(systemName: "eye.slash")
                Text("This device doesn't support augmented reality.")
            }
        case .interrupted:
            StatusCard {
                Image(systemName: "pause.circle")
                Text("The camera is paused.")
            }
        case .failed:
            StatusCard {
                Image(systemName: "exclamationmark.triangle")
                Text("The ghost couldn't be summoned.")
                Button("Try Again") { model.retry() }
                    .buttonStyle(SpookyButtonStyle())
            }
        case .running:
            // Mode dunia memakai coaching overlay bawaan ARKit untuk mencari permukaan
            if model.mode == .face && !model.isTargetFound {
                StatusCard {
                    Image(systemName: "face.smiling")
                        .symbolEffect(.breathe)
                    Text("Point the front camera at your face.")
                }
            }
        }
    }
}

// MARK: - Komponen

/// Tombol shutter besar: cincin kabut dengan isi warna aksen.
private struct ShutterButtonStyle: ButtonStyle {
    @Environment(\.spookyAccent) private var accent
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 26, weight: .bold))
            .foregroundStyle(accent.onColor)
            .frame(width: 66, height: 66)
            .background(Circle().fill(accent.color))
            .padding(6)
            .overlay(Circle().strokeBorder(Spooky.mist, lineWidth: 4))
            .shadow(color: accent.color.opacity(0.6), radius: 16)
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

private struct StatusCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        SpookyCard {
            VStack(spacing: 12) {
                content
            }
            .font(.spooky(.headline, weight: .semibold))
            .foregroundStyle(Spooky.mist)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 40)
    }
}

private struct GhostInfoCard: View {
    let ghost: Ghost
    @Environment(\.spookyAccent) private var accent

    var body: some View {
        SpookyCard {
            VStack(alignment: .leading, spacing: 10) {
                Text(ghost.name)
                    .font(.spooky(.title2, weight: .black))
                    .foregroundStyle(accent.color)

                Text(ghost.lore)
                    .font(.spooky(.body, weight: .medium))
                    .foregroundStyle(Spooky.mist)
            }
        }
    }
}
