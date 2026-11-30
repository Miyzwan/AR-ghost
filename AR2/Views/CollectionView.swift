//
//  CollectionView.swift
//  AR2
//

import SwiftUI

/// Koleksi hadiah naik level: gelar, bingkai foto, dan aura. Yang sudah terbuka bisa dipakai.
struct CollectionView: View {
    @AppStorage(AppSettings.playerXP) private var playerXP = 0
    @AppStorage(AppSettings.equippedTitle) private var equippedTitle = CosmeticCatalog.defaultTitle.id
    @AppStorage(AppSettings.equippedFrame) private var equippedFrame = ""
    @AppStorage(AppSettings.equippedAura) private var equippedAura = ""
    @AppStorage(AppSettings.hapticsEnabled) private var hapticsEnabled = true
    @Environment(\.dismiss) private var dismiss
    @Environment(\.spookyAccent) private var accent

    private var level: Int { PlayerProgress.level(forXP: playerXP) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    XPBar(xp: playerXP)
                    section("Titles", kind: .title, selection: $equippedTitle, allowsNone: false)
                    section("Frames", kind: .frame, selection: $equippedFrame, allowsNone: true)
                    section("Auras", kind: .aura, selection: $equippedAura, allowsNone: true)
                }
                .padding(20)
            }
            .background(SpookyBackground())
            .navigationTitle(Text("Collection"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .fontDesign(.rounded)
        .tint(Spooky.mist)
        .sensoryFeedback(trigger: "\(equippedTitle)|\(equippedFrame)|\(equippedAura)") { _, _ in
            hapticsEnabled ? .selection : nil
        }
    }

    private func section(_ title: LocalizedStringResource, kind: CosmeticKind, selection: Binding<String>, allowsNone: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.spooky(.title3, weight: .black))
                .foregroundStyle(Spooky.mist)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 12)], spacing: 12) {
                if allowsNone {
                    CosmeticTile(cosmetic: nil, isUnlocked: true, isEquipped: selection.wrappedValue.isEmpty) {
                        selection.wrappedValue = ""
                    }
                }
                ForEach(CosmeticCatalog.all.filter { $0.kind == kind }) { cosmetic in
                    let unlocked = cosmetic.level <= level
                    CosmeticTile(cosmetic: cosmetic, isUnlocked: unlocked, isEquipped: selection.wrappedValue == cosmetic.id) {
                        if unlocked { selection.wrappedValue = cosmetic.id }
                    }
                }
            }
        }
    }
}

private struct CosmeticTile: View {
    /// `nil` berarti "tanpa bingkai/aura".
    let cosmetic: Cosmetic?
    let isUnlocked: Bool
    let isEquipped: Bool
    let action: () -> Void
    @Environment(\.spookyAccent) private var accent

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                if let cosmetic {
                    CosmeticBadge(cosmetic: cosmetic, size: 46)
                    Text(cosmetic.name)
                        .font(.spooky(.caption2, weight: .bold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                } else {
                    Image(systemName: "circle.slash")
                        .font(.system(size: 30))
                        .frame(width: 46, height: 46)
                    Text("None")
                        .font(.spooky(.caption2, weight: .bold))
                }
                if let cosmetic, !isUnlocked {
                    Label("Lv \(cosmetic.level)", systemImage: "lock.fill")
                        .font(.spooky(.caption2, weight: .heavy))
                }
            }
            .foregroundStyle(Spooky.mist)
            .frame(maxWidth: .infinity, minHeight: 104)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 16).fill(Spooky.night.opacity(0.6)))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(isEquipped ? accent.color : .clear, lineWidth: 3))
            .opacity(isUnlocked ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!isUnlocked)
        .accessibilityAddTraits(isEquipped ? .isSelected : [])
    }
}
