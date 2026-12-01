//
//  RoundHUDView.swift
//  AR2
//

import SwiftUI

/// Baris status ronde: nyawa, skor (dengan "+poin" yang meletup), dan pengali kombo.
struct RoundStatusBar: View {
    let hud: RoundHUDState
    /// "+poin" di bawah skor hanya bila posisi hantu di layar tidak diketahui; biasanya angka
    /// meletup dari tubuh hantu (`CheerLayer`).
    var showsPointsPop = true
    @Environment(\.spookyAccent) private var accent
    @State private var showPoints = false

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 3) {
                ForEach(0..<RoundRules.hearts, id: \.self) { index in
                    Image(systemName: index < hud.hearts ? "heart.fill" : "heart")
                        .foregroundStyle(index < hud.hearts ? Spooky.blood : Spooky.mistDim)
                        .symbolEffect(.bounce, value: hud.missCount)
                }
            }
            .font(.system(size: 15, weight: .bold))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(hud.hearts) lives left"))

            Text(hud.score, format: .number)
                .font(.spooky(.headline, weight: .black))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(hud.score)))
                .animation(.spring(duration: 0.3), value: hud.score)
                .foregroundStyle(Spooky.mist)
                .overlay(alignment: .bottom) {
                    if showPoints {
                        Text(verbatim: "+\(hud.lastPoints)")
                            .font(.spooky(.caption, weight: .heavy))
                            .foregroundStyle(accent.color)
                            .offset(y: 18)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }

            if hud.multiplier > 1 {
                Text(verbatim: "x\(hud.multiplier) 🔥")
                    .font(.spooky(.subheadline, weight: .heavy))
                    .foregroundStyle(accent.onColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(accent.color))
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Capsule().fill(Spooky.night.opacity(0.55)))
        .animation(.spring(duration: 0.3), value: hud.multiplier)
        .task(id: hud.successCount) {
            guard showsPointsPop, hud.successCount > 0, hud.lastPoints > 0 else { return }
            withAnimation(.spring(duration: 0.3)) { showPoints = true }
            try? await Task.sleep(for: .seconds(0.8))
            withAnimation(.easeIn(duration: 0.2)) { showPoints = false }
        }
    }
}

/// Perintah hantu: mahkota "Ghost says:" untuk perintah asli, tanpa mahkota (hijau lendir) untuk
/// jebakan. Terisi selama gestur ditahan; cincin di kanan menunjukkan sisa waktu.
struct CommandChip: View {
    let command: Command
    let timeFraction: Double
    let progress: Double
    /// Tutorial tidak punya batas waktu.
    var showsTimer = true
    @Environment(\.spookyAccent) private var accent

    private static let trapColor = Color(red: 0.4, green: 1, blue: 0.3)
    private var fill: Color { command.isTrap ? Self.trapColor : accent.color }
    private var ink: Color { command.isTrap ? Spooky.night : accent.onColor }

    var body: some View {
        VStack(spacing: 6) {
            if !command.isTrap {
                Text("👑 Ghost says:")
                    .font(.spooky(.subheadline, weight: .heavy))
                    .foregroundStyle(Spooky.mist)
                    .shadow(color: fill.opacity(0.8), radius: 6)
            }

            HStack(spacing: 12) {
                Image(systemName: command.gesture.symbol)
                    .font(.system(size: 26, weight: .bold))
                Text(command.gesture.instruction)
                    .font(.spooky(.title3, weight: .black))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                if showsTimer {
                    TimerRing(fraction: timeFraction, color: ink)
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(fill)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Rectangle()
                                .fill(.white.opacity(0.4))
                                .frame(width: proxy.size.width * min(max(progress, 0), 1))
                        }
                    }
                    .clipShape(.rect(cornerRadius: 22, style: .continuous))
                    .animation(.linear(duration: 0.1), value: progress)
            }
            .shadow(color: fill.opacity(0.6), radius: 14)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Cara chip perintah pergi: membesar dan berkedip putih (berhasil), meleleh (jebakan dilewati),
/// atau memudar (meleset).
extension AnyTransition {
    static func chipExit(_ exit: ChipExit) -> AnyTransition {
        switch exit {
        case .pop:
            .modifier(active: ChipExitModifier(scale: 1.15, brightness: 0.6, drop: 0, opacity: 0), identity: ChipExitModifier())
                .animation(.easeOut(duration: 0.2))
        case .melt:
            .modifier(active: ChipExitModifier(scale: 0.95, brightness: 0, drop: 30, opacity: 0), identity: ChipExitModifier())
                .animation(.easeIn(duration: 0.3))
        case .fade:
            .opacity
        }
    }
}

private struct ChipExitModifier: ViewModifier {
    var scale: CGFloat = 1
    var brightness: Double = 0
    var drop: CGFloat = 0
    var opacity: Double = 1

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .brightness(brightness)
            .offset(y: drop)
            .opacity(opacity)
    }
}

/// "COMBO x3!" sebentar saat pengali kombo naik.
struct ComboBanner: View {
    let multiplier: Int
    @Environment(\.spookyAccent) private var accent

    var body: some View {
        Text("COMBO x\(multiplier)!")
            .font(.system(size: 40, weight: .black, design: .rounded))
            .foregroundStyle(accent.color)
            .shadow(color: accent.color.opacity(0.8), radius: 12)
            .shadow(color: .black.opacity(0.5), radius: 2, y: 2)
            .rotationEffect(.degrees(-4))
            .accessibilityLabel(Text("COMBO x\(multiplier)!"))
    }
}

/// Sisa waktu perintah.
private struct TimerRing: View {
    let fraction: Double
    let color: Color

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.25), lineWidth: 5)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1.0 / 30), value: fraction)
        }
        .frame(width: 30, height: 30)
        .accessibilityHidden(true)
    }
}

/// Angka 3-2-1 sebelum perintah pertama (dan setelah jeda).
struct CountdownView: View {
    let value: Int
    @Environment(\.spookyAccent) private var accent

    var body: some View {
        Text(value, format: .number)
            .font(.system(size: 120, weight: .black, design: .rounded))
            .foregroundStyle(Spooky.mist)
            .shadow(color: accent.color, radius: 24)
            .id(value)
            .transition(.scale(scale: 1.8).combined(with: .opacity))
            .accessibilityLabel(Text("\(value)"))
    }
}

/// Menu jeda: lanjut, ulang, atau keluar.
struct PauseMenuView: View {
    let onResume: () -> Void
    let onRestart: () -> Void
    let onQuit: () -> Void

    var body: some View {
        SpookyCard {
            VStack(spacing: 14) {
                Text("Paused")
                    .font(.spooky(.title, weight: .black))
                    .foregroundStyle(Spooky.mist)
                Button("Resume", action: onResume)
                    .buttonStyle(SpookyButtonStyle())
                Button("Restart", action: onRestart)
                    .buttonStyle(SpookyTextButtonStyle())
                Button("Quit", action: onQuit)
                    .buttonStyle(SpookyTextButtonStyle())
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 48)
    }
}

/// Kartu kecil saat ronde menunggu sesuatu dari pemain (wajah, lantai, atau telapak).
struct RoundNoticeCard: View {
    let reason: PauseReason
    let worldMode: Bool

    var body: some View {
        Label {
            switch reason {
            case .needsHand: Text("Raise your palm ✋")
            default: Text(worldMode ? "Point at the floor again" : "Where's your face? 👀")
            }
        } icon: {
            Image(systemName: reason == .needsHand ? "hand.raised.fill" : "viewfinder")
        }
        .font(.spooky(.headline, weight: .heavy))
        .foregroundStyle(Spooky.mist)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Capsule().fill(Spooky.night.opacity(0.75)))
    }
}

/// Tepi layar berdenyut merah saat nyawa tinggal satu.
struct DangerVignette: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PhaseAnimator([0.35, 1.0]) { intensity in
            RadialGradient(
                colors: [.clear, Spooky.blood.opacity(0.5 * (reduceMotion ? 0.7 : intensity))],
                center: .center,
                startRadius: 140,
                endRadius: 560
            )
        } animation: { _ in
            reduceMotion ? nil : .easeInOut(duration: 0.6)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
