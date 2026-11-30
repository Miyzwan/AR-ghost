//
//  RoundResultView.swift
//  AR2
//

import SwiftUI

/// Layar hasil ronde: skor, rekor, bintang, bar XP (dengan kartu naik level), foto, dan tombol
/// "Again!". Tampil di atas kamera AR, jadi kamera tidak perlu dimulai ulang.
struct RoundResultView: View {
    let summary: RoundSummary
    let ghost: Ghost
    let photo: UIImage?
    let onAgain: () -> Void
    let onTry: (String) -> Void
    let onHome: () -> Void

    @AppStorage(AppSettings.playerXP) private var playerXP = 0
    @AppStorage(AppSettings.ghostRecords) private var recordsJSON = ""
    @AppStorage(AppSettings.hapticsEnabled) private var hapticsEnabled = true
    @Environment(\.spookyAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var litStars = 0
    @State private var shownXP = 0
    @State private var levelUpIndex: Int?

    private var best: Int {
        SavedProgress.decodeRecords(recordsJSON)[summary.ghostID]?.best ?? summary.score
    }

    private var ghostName: String { String(localized: ghost.name) }

    private var unlockedGhost: Ghost? {
        summary.newlyUnlocked.first.map { GhostCatalog.ghost(withID: $0) }
    }

    /// ★ pertama di hantu terakhir: semua hantu sudah terbuka.
    private var unlockedEverything: Bool {
        summary.ghostID == GhostCatalog.all.last?.id && summary.newStars > 0 && summary.stars == summary.newStars
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    header
                    StarRow(lit: litStars)
                    XPBar(xp: shownXP)
                    if let photo {
                        photoCard(photo)
                    }
                    buttons
                }
                .padding(24)
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)

            if let index = levelUpIndex, summary.rewards.indices.contains(index) {
                LevelUpView(reward: summary.rewards[index], level: summary.levelBefore + index + 1, jingle: ghost.voice.jingle) {
                    advanceLevelUp()
                }
                .id(index)
                .transition(.scale(scale: 0.5).combined(with: .opacity))
            }
        }
        .sensoryFeedback(trigger: litStars) { _, new in
            hapticsEnabled && new > 0 ? .impact(weight: .light) : nil
        }
        .sensoryFeedback(trigger: levelUpIndex) { _, new in
            hapticsEnabled && new != nil ? .success : nil
        }
        .task { await reveal() }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text(summary.outcome == .won ? "You befriended \(ghostName)!" : "\(ghostName) wins!")
                .font(.spooky(.title2, weight: .black))
                .foregroundStyle(accent.color)
                .multilineTextAlignment(.center)

            Text(summary.score, format: .number)
                .font(.system(size: 64, weight: .black, design: .rounded))
                .foregroundStyle(Spooky.mist)
                .contentTransition(.numericText())

            HStack(spacing: 8) {
                Text("Best: \(best)")
                    .font(.spooky(.subheadline, weight: .semibold))
                    .foregroundStyle(Spooky.mistDim)
                if summary.isNewBest {
                    Text("New record!")
                        .font(.spooky(.caption, weight: .heavy))
                        .foregroundStyle(accent.onColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(accent.color))
                }
            }

            if unlockedEverything {
                Label("All ghosts unlocked!", systemImage: "sparkles")
                    .font(.spooky(.headline, weight: .heavy))
                    .foregroundStyle(Spooky.mist)
            }
        }
    }

    private func photoCard(_ photo: UIImage) -> some View {
        ShareLink(
            item: Image(uiImage: photo),
            preview: SharePreview(Text(verbatim: "AR Ghost"), image: Image(uiImage: photo))
        ) {
            Image(uiImage: photo)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 220)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.headline)
                        .foregroundStyle(accent.onColor)
                        .padding(10)
                        .background(Circle().fill(accent.color))
                        .padding(10)
                }
        }
        .accessibilityLabel(Text("Share your ghost photo"))
    }

    private var buttons: some View {
        VStack(spacing: 10) {
            Button("Again!", action: onAgain)
                .buttonStyle(SpookyButtonStyle())
            if let unlockedGhost {
                Button("Try \(String(localized: unlockedGhost.name))") { onTry(unlockedGhost.id) }
                    .buttonStyle(SpookyTextButtonStyle())
            }
            Button("Other ghosts", action: onHome)
                .buttonStyle(SpookyTextButtonStyle())
        }
    }

    /// Bintang menyala satu per satu, bar XP terisi, lalu kartu naik level berurutan.
    private func reveal() async {
        let before = max(playerXP - summary.xpGained, 0)
        shownXP = before
        guard !reduceMotion else {
            litStars = summary.stars
            shownXP = playerXP
            levelUpIndex = summary.rewards.isEmpty ? nil : 0
            return
        }
        for star in 0..<summary.stars {
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(.spring(duration: 0.4, bounce: 0.6)) { litStars = star + 1 }
        }
        try? await Task.sleep(for: .seconds(0.3))
        withAnimation(.easeOut(duration: 1)) { shownXP = playerXP }
        try? await Task.sleep(for: .seconds(1.1))
        if !summary.rewards.isEmpty {
            withAnimation(.spring(duration: 0.4)) { levelUpIndex = 0 }
        }
    }

    private func advanceLevelUp() {
        guard let index = levelUpIndex else { return }
        withAnimation(.spring(duration: 0.4)) {
            levelUpIndex = index + 1 < summary.rewards.count ? index + 1 : nil
        }
    }
}

private struct StarRow: View {
    let lit: Int
    @Environment(\.spookyAccent) private var accent

    var body: some View {
        HStack(spacing: 10) {
            ForEach(0..<3, id: \.self) { index in
                Image(systemName: index < lit ? "star.fill" : "star")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(index < lit ? accent.color : Spooky.mistDim)
                    .scaleEffect(index < lit ? 1.1 : 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(lit) of 3 stars"))
    }
}

/// Level pemain dan bar XP. Dipakai juga di Home.
struct XPBar: View {
    let xp: Int
    var compact = false
    @Environment(\.spookyAccent) private var accent

    private var progress: PlayerProgress.Progress { PlayerProgress.progress(forXP: xp) }

    var body: some View {
        HStack(spacing: 10) {
            Text("Lv \(progress.level)")
                .font(.spooky(compact ? .subheadline : .headline, weight: .black))
                .foregroundStyle(Spooky.mist)
                .contentTransition(.numericText())
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Spooky.mist.opacity(0.2))
                    Capsule()
                        .fill(accent.color)
                        .frame(width: proxy.size.width * fraction)
                }
            }
            .frame(height: compact ? 8 : 12)
            if !compact {
                Group {
                    if progress.isMax {
                        Text("MAX")
                    } else {
                        Text(verbatim: "\(progress.current)/\(progress.needed)")
                    }
                }
                .font(.spooky(.caption, weight: .bold))
                .foregroundStyle(Spooky.mistDim)
                .monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Level \(progress.level)"))
    }

    private var fraction: CGFloat {
        guard progress.needed > 0 else { return 1 }
        return CGFloat(min(max(Double(progress.current) / Double(progress.needed), 0), 1))
    }
}

/// Kartu "LEVEL UP!" dengan hadiahnya. Ketuk untuk lanjut ke kartu berikutnya.
struct LevelUpView: View {
    let reward: Cosmetic
    let level: Int
    /// Jingle khas hantu yang baru dimainkan.
    let jingle: String
    let onContinue: () -> Void
    @Environment(\.spookyAccent) private var accent

    var body: some View {
        Button(action: onContinue) {
            SpookyCard {
                VStack(spacing: 12) {
                    Text("LEVEL UP!")
                        .font(.spooky(.largeTitle, weight: .black))
                        .foregroundStyle(accent.color)
                    Text("Lv \(level)")
                        .font(.spooky(.title2, weight: .heavy))
                        .foregroundStyle(Spooky.mist)
                    CosmeticBadge(cosmetic: reward, size: 72)
                    Text(reward.name)
                        .font(.spooky(.headline, weight: .bold))
                        .foregroundStyle(Spooky.mist)
                    Text("Tap to continue")
                        .font(.spooky(.caption, weight: .medium))
                        .foregroundStyle(Spooky.mistDim)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 40)
        }
        .buttonStyle(.plain)
        .onAppear { SoundManager.shared.play(sound: jingle, volume: 0.8) }
    }
}

/// Gambar kecil satu kosmetik: emoji bingkai, bulatan warna aura, atau ikon gelar.
struct CosmeticBadge: View {
    let cosmetic: Cosmetic
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: Double(cosmetic.color.x), green: Double(cosmetic.color.y), blue: Double(cosmetic.color.z)).opacity(cosmetic.kind == .aura ? 1 : 0.25))
            switch cosmetic.kind {
            case .frame:
                Text(verbatim: cosmetic.symbol ?? "🖼️")
                    .font(.system(size: size * 0.5))
            case .title:
                Image(systemName: "crown.fill")
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(Spooky.mist)
            case .aura:
                Image(systemName: "sparkles")
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(Spooky.night)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
