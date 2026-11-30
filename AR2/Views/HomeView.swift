//
//  HomeView.swift
//  AR2
//

import SwiftUI

struct HomeView: View {
    @Binding var isARActive: Bool
    /// `Ghost.id` yang akan dipanggil ke AR.
    @Binding var selectedGhostID: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppSettings.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(AppSettings.completedStories) private var completedStories = ""
    @AppStorage(AppSettings.ghostRecords) private var recordsJSON = ""
    @AppStorage(AppSettings.playerXP) private var playerXP = 0
    @AppStorage(AppSettings.equippedTitle) private var equippedTitleID = CosmeticCatalog.defaultTitle.id
    @State private var showSettings = false
    @State private var showCollection = false
    @State private var isGlowing = false

    private let mode = ARMode.preferred

    private var selectedIndex: Int { GhostCatalog.index(ofID: selectedGhostID) }
    private var selectedGhost: Ghost { GhostCatalog.all[selectedIndex] }
    private var progress: SavedProgress { SavedProgress(records: SavedProgress.decodeRecords(recordsJSON), xp: playerXP) }
    private var legacyCompleted: Set<String> { StoryCompletion.ids(in: completedStories) }
    private var ids: [String] { GhostCatalog.all.map(\.id) }

    private func isUnlocked(_ index: Int) -> Bool {
        ProgressRules.isUnlocked(index: index, ids: ids, progress: progress, legacyCompleted: legacyCompleted)
    }

    private func stars(_ index: Int) -> Int { progress.records[ids[index]]?.stars ?? 0 }
    private var isSelectedUnlocked: Bool { isUnlocked(selectedIndex) }
    private var totalStars: Int { ids.indices.reduce(0) { $0 + stars($1) } }
    private var title: Cosmetic { CosmeticCatalog.cosmetic(withID: equippedTitleID) ?? CosmeticCatalog.defaultTitle }

    var body: some View {
        ZStack {
            SpookyBackground()

            VStack(spacing: 0) {
                // Bintang utama: hantu pilihan dalam 3D, geser untuk ganti
                GhostHeroView(ghost: selectedGhost)
                    // Level terkunci: siluet gelap dengan gembok
                    .brightness(isSelectedUnlocked ? 0 : -0.6)
                    .saturation(isSelectedUnlocked ? 1 : 0)
                    .overlay {
                        if !isSelectedUnlocked {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 44, weight: .bold))
                                .foregroundStyle(Spooky.mist)
                                .shadow(radius: 10)
                        }
                    }
                    .id(selectedGhost.id)
                    // Hantu lama memudar mengecil, hantu baru muncul membesar
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.7).combined(with: .opacity))
                    .frame(minHeight: 150, maxHeight: 320)
                    .padding(.top, 40)
                    .contentShape(.rect)
                    .gesture(swipeGesture)

                ghostPicker

                VStack(spacing: 14) {
                    Text(verbatim: "AR GHOST")
                        .font(.system(size: 54, weight: .black, design: .rounded))
                        .tracking(6)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(
                            LinearGradient(colors: [.white, Spooky.mist, Spooky.pumpkin], startPoint: .top, endPoint: .bottom)
                        )
                        .shadow(color: Spooky.pumpkin.opacity(isGlowing ? 0.7 : 0.3), radius: 18)
                        .accessibilityAddTraits(.isHeader)

                    Text("Pick your ghost. Cute… until it isn't.")
                        .font(.spooky(.title3, weight: .medium))
                        .foregroundStyle(Spooky.mistDim)
                        .multilineTextAlignment(.center)

                    modeChip
                        .padding(.top, 4)
                }
                .padding(.top, 20)

                Spacer(minLength: 24)

                VStack(spacing: 8) {
                    if isSelectedUnlocked {
                        Button("PLAY") {
                            isARActive = true
                        }
                        .buttonStyle(SpookyButtonStyle())
                    } else {
                        Button("LOCKED") {}
                            .buttonStyle(SpookyButtonStyle())
                            .disabled(true)
                        Text(unlockHint)
                            .font(.spooky(.footnote, weight: .semibold))
                            .foregroundStyle(Spooky.mistDim)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 32)
            .frame(maxWidth: 600)
        }
        .overlay(alignment: .topLeading) {
            playerBadge
                .padding(20)
        }
        .overlay(alignment: .topTrailing) {
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
            }
            .buttonStyle(SpookyIconButtonStyle())
            .accessibilityLabel(Text("Settings"))
            .padding(20)
        }
        .environment(\.spookyAccent, .for(selectedGhost))
        .animation(.easeInOut(duration: 0.4), value: selectedGhost.mood)
        .sensoryFeedback(trigger: selectedGhostID) { _, _ in
            hapticsEnabled ? .selection : nil
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showCollection) {
            CollectionView()
                .environment(\.spookyAccent, .for(selectedGhost))
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                isGlowing = true
            }
        }
    }

    // --- Pemilih hantu: panah kiri/kanan, nama, dan titik halaman ---
    private var ghostPicker: some View {
        HStack(spacing: 12) {
            Button {
                select(offset: -1)
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(SpookyIconButtonStyle(size: 44))
            .accessibilityHidden(true)

            VStack(spacing: 10) {
                Text("LEVEL \(selectedIndex + 1)")
                    .font(.spooky(.caption, weight: .heavy))
                    .tracking(2)
                    .foregroundStyle(Spooky.pumpkin)

                HStack(spacing: 6) {
                    Text(selectedGhost.name)
                        .font(.spooky(.headline, weight: .heavy))
                        .foregroundStyle(Spooky.mist)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .contentTransition(.opacity)

                }
                .frame(maxWidth: .infinity)

                // Bintang dan rekor level ini
                HStack(spacing: 8) {
                    HStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { star in
                            Image(systemName: star < stars(selectedIndex) ? "star.fill" : "star")
                                .foregroundStyle(star < stars(selectedIndex) ? Spooky.pumpkin : Spooky.mistDim)
                        }
                    }
                    if let best = progress.records[selectedGhost.id]?.best, best > 0 {
                        Text("Best \(best)")
                            .foregroundStyle(Spooky.mistDim)
                    }
                }
                .font(.spooky(.caption, weight: .bold))

                PageDots(count: GhostCatalog.all.count, current: selectedIndex, completed: ids.indices.map { stars($0) > 0 })

                Text("\(totalStars)/\(GhostCatalog.all.count * 3) ★")
                    .font(.spooky(.caption, weight: .semibold))
                    .foregroundStyle(Spooky.mistDim)
            }

            Button {
                select(offset: 1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .buttonStyle(SpookyIconButtonStyle(size: 44))
            .accessibilityHidden(true)
        }
        // VoiceOver: satu elemen yang bisa digeser naik/turun
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Ghost"))
        .accessibilityValue(
            isSelectedUnlocked
                ? Text("Level \(selectedIndex + 1), \(String(localized: selectedGhost.name)), \(stars(selectedIndex)) of 3 stars")
                : Text("Level \(selectedIndex + 1), \(String(localized: selectedGhost.name)), locked")
        )
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: select(offset: 1)
            case .decrement: select(offset: -1)
            @unknown default: break
            }
        }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                select(offset: value.translation.width < 0 ? 1 : -1)
            }
    }

    /// Pindah ke hantu sebelah (berputar di ujung daftar).
    private func select(offset: Int) {
        let count = GhostCatalog.all.count
        let next = (selectedIndex + offset + count) % count
        withAnimation(.spring(duration: 0.45)) {
            selectedGhostID = GhostCatalog.all[next].id
        }
    }

    /// Syarat membuka level yang terkunci: ★ di level sebelumnya atau level pemain.
    private var unlockHint: LocalizedStringResource {
        let previous = String(localized: GhostCatalog.all[max(selectedIndex - 1, 0)].name)
        return "Get a ★ on \(previous) or reach Lv \(ProgressRules.requiredLevel(index: selectedIndex))"
    }

    // --- Level pemain, gelar, dan tombol Koleksi ---
    private var playerBadge: some View {
        Button {
            showCollection = true
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                XPBar(xp: playerXP, compact: true)
                    .frame(width: 130)
                Text(title.name)
                    .font(.spooky(.caption, weight: .bold))
                    .foregroundStyle(Spooky.mistDim)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Collection"))
    }

    // Memberi tahu di mana hantu akan muncul, sesuai kamera perangkat
    private var modeChip: some View {
        Label {
            switch mode {
            case .face: Text("Hides around your head, shoulders, and hands")
            case .world: Text("Appears on a floor or table")
            }
        } icon: {
            Image(systemName: mode == .face ? "face.smiling" : "square.3.layers.3d.down.right")
        }
        .font(.spooky(.subheadline, weight: .semibold))
        .foregroundStyle(Spooky.mist)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .capsule)
    }
}

/// Titik-titik kecil penanda hantu ke berapa yang dipilih; hantu yang ceritanya selesai lebih terang.
private struct PageDots: View {
    let count: Int
    let current: Int
    let completed: [Bool]
    @Environment(\.spookyAccent) private var accent

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? accent.color : Spooky.mist.opacity(completed[index] ? 0.8 : 0.3))
                    .frame(width: index == current ? 18 : 6, height: 6)
            }
        }
        .animation(.spring(duration: 0.3), value: current)
    }
}

#Preview {
    ContentView() // Gunakan ContentView untuk preview agar state bisa dikelola dengan baik
}
