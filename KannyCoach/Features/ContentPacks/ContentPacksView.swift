import SwiftData
import SwiftUI

struct ContentPacksView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var installedPacks: [InstalledContentPack]
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section {
                ContentPackSafetyCard()
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 8, trailing: 0))
            }

            Section(L10n.string("content.installed", fallback: "インストール済み")) {
                if installedPacks.isEmpty {
                    ContentUnavailableView(
                        L10n.string("content.empty", fallback: "追加のコンテンツパックはありません"),
                        systemImage: "shippingbox",
                        description: Text(L10n.string("content.emptyDescription", fallback: "コアコンテンツはオフラインで利用できます。"))
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(installedPacks, id: \.packID) { pack in
                        InstalledPackRow(pack: pack, onToggle: { enabled in
                            setEnabled(pack, enabled: enabled)
                        })
                    }
                }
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
        .navigationTitle(KannyStrings.contentPacks)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func setEnabled(_ pack: InstalledContentPack, enabled: Bool) {
        do {
            try ProgressRepository(modelContext: modelContext).setPackEnabled(pack, enabled: enabled)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ContentPackSafetyCard: View {
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(KannyPalette.teal)
            VStack(alignment: .leading, spacing: 5) {
                Text(L10n.string("content.validationTitle", fallback: "検証済みの戦術データだけを使います"))
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
                Text(L10n.string("content.validationDescription", fallback: "manifest、互換性、チェックサム、5カード構成、遷移と用語リンクを確認したパックだけが有効になります。"))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .kannyCardSurface()
    }
}

private struct InstalledPackRow: View {
    let pack: InstalledContentPack
    let onToggle: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(pack.displayNameJP, systemImage: "shippingbox.fill")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
                Spacer()
                Toggle("", isOn: Binding(get: { pack.isEnabled }, set: onToggle))
                    .labelsHidden()
                    .accessibilityLabel(L10n.string("content.enabled", fallback: "このパックを有効にする"))
            }
            Text(L10n.string("content.version", fallback: "バージョン") + " " + pack.version + "  ·  " + pack.engineCompatibilityRange)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(KannyPalette.ink.opacity(0.62))
            Label(L10n.string("content.verified", fallback: "チェックサム検証済み"), systemImage: "checkmark.seal.fill")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(KannyPalette.teal)
        }
        .padding(.vertical, 4)
    }
}

struct ContentPackValidationSummaryView: View {
    let report: ContentPackValidationReport

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(
                report.isValid
                    ? L10n.string("content.validationPassed", fallback: "検証に合格しました")
                    : L10n.string("content.validationFailed", fallback: "検証に失敗しました"),
                systemImage: report.isValid ? "checkmark.seal.fill" : "xmark.seal.fill"
            )
            .font(.system(size: 17, weight: .black, design: .rounded))
            .foregroundStyle(report.isValid ? KannyPalette.teal : KannyPalette.coral)

            if report.issues.isEmpty {
                Text(L10n.string("content.validationNoIssues", fallback: "必須ファイル、戦術参照、チェックサムを確認しました。"))
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.7))
            } else {
                ForEach(Array(report.issues.enumerated()), id: \.offset) { _, issue in
                    Text("• \(issue.localizedDescription)")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(KannyPalette.ink.opacity(0.74))
                }
            }
        }
        .padding(16)
        .kannyCardSurface()
    }
}
