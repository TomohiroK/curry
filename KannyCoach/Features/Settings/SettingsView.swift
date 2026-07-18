import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext

    @State private var progress: PlayerProgress?
    @State private var selectedDifficulty: PlayerDifficultyPreference = .normal
    @State private var reducedMotionEnabled = false
    @State private var soundEnabled = true
    @State private var hapticsEnabled = true
    @State private var errorMessage: String?

    let onShowContentPacks: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(L10n.string("settings.difficulty", fallback: "難易度"), selection: $selectedDifficulty) {
                        ForEach(PlayerDifficultyPreference.allCases) { difficulty in
                            Text(difficulty.displayNameJP).tag(difficulty)
                        }
                    }
                    .accessibilityHint(L10n.string("settings.difficultyHint", fallback: "守備の予測とペナルティの強さを設定します。"))
                } header: {
                    Text(L10n.string("settings.gameplay", fallback: "ゲームプレイ"))
                } footer: {
                    Text(difficultyDescription)
                }

                Section(L10n.string("settings.accessibility", fallback: "アクセシビリティ")) {
                    Toggle(L10n.string("settings.reducedMotion", fallback: "動きを減らす"), isOn: $reducedMotionEnabled)
                    Text(L10n.string("settings.reducedMotionHint", fallback: "演出を短くしても、戦術上の経過時間は変わりません。"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section(L10n.string("settings.feedback", fallback: "サウンドとフィードバック")) {
                    Toggle(L10n.string("settings.sound", fallback: "サウンド"), isOn: $soundEnabled)
                    Toggle(L10n.string("settings.haptics", fallback: "触覚フィードバック"), isOn: $hapticsEnabled)
                }

                Section(L10n.string("settings.offline", fallback: "オフラインコンテンツ")) {
                    Button(action: onShowContentPacks) {
                        HStack {
                            Label(KannyStrings.contentPacks, systemImage: "shippingbox.fill")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(KannyPalette.ink)
                    Text(L10n.string("settings.offlineHint", fallback: "検証済みのパックは、インストール後もオフラインで利用できます。"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(KannyPalette.coral)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(KannyPalette.paper.ignoresSafeArea())
            .navigationTitle(L10n.string("settings.title", fallback: "設定"))
        }
        .task { loadSettings() }
        .onChange(of: selectedDifficulty) { _, _ in persistSettings() }
        .onChange(of: reducedMotionEnabled) { _, _ in persistSettings() }
        .onChange(of: soundEnabled) { _, _ in persistSettings() }
        .onChange(of: hapticsEnabled) { _, _ in persistSettings() }
    }

    private var difficultyDescription: String {
        switch selectedDifficulty {
        case .easy:
            L10n.string("settings.difficulty.easy", fallback: "間違えても局面は悪化しにくく、時間を使って学べます。")
        case .normal:
            L10n.string("settings.difficulty.normal", fallback: "守備の予測や相性ミスで、次の局面が具体的に厳しくなります。")
        case .hard:
            L10n.string("settings.difficulty.hard", fallback: "予測どおりの選択や不適合な動きは、守備に止められることがあります。")
        }
    }

    private func loadSettings() {
        guard progress == nil else { return }
        do {
            let loadedProgress = try ProgressRepository(modelContext: modelContext).loadOrCreateProgress()
            progress = loadedProgress
            selectedDifficulty = loadedProgress.preferredDifficulty
            reducedMotionEnabled = loadedProgress.reducedMotionEnabled
            soundEnabled = loadedProgress.soundEnabled
            hapticsEnabled = loadedProgress.hapticsEnabled
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func persistSettings() {
        guard let progress else { return }
        do {
            try ProgressRepository(modelContext: modelContext).saveSettings(
                progress: progress,
                difficulty: selectedDifficulty,
                reducedMotionEnabled: reducedMotionEnabled,
                soundEnabled: soundEnabled,
                hapticsEnabled: hapticsEnabled
            )
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
