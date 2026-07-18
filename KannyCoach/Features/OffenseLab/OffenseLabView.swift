import SwiftUI

struct OffenseLabView: View {
    let concepts: [LearningConcept]
    let onStartPractice: () -> Void

    init(concepts: [LearningConcept] = LearningCatalog.offense, onStartPractice: @escaping () -> Void) {
        self.concepts = concepts
        self.onStartPractice = onStartPractice
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    KannySectionHeader(
                        eyebrow: L10n.string("lab.offense.eyebrow", fallback: "OFFENSE LAB"),
                        title: L10n.string("lab.offense.title", fallback: "攻撃を学ぶ"),
                        subtitle: L10n.string("lab.offense.subtitle", fallback: "Kannyの受け口をつくる、連続した動きを学ぼう。")
                    )

                    ForEach(concepts) { concept in
                        NavigationLink(value: concept) {
                            LearningConceptRow(concept: concept, accent: KannyPalette.teal)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
            }
            .background(KannyPalette.paper.ignoresSafeArea())
            .navigationDestination(for: LearningConcept.self) { concept in
                LearningConceptDetailView(concept: concept, onStartPractice: onStartPractice)
            }
        }
    }
}

struct LearningConceptRow: View {
    let concept: LearningConcept
    let accent: Color

    var body: some View {
        HStack(spacing: 15) {
            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(accent.opacity(0.13))
                Image(systemName: concept.kind == .defense ? "shield.lefthalf.filled" : "arrow.triangle.turn.up.right.diamond.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(accent)
            }
            .frame(width: 58, height: 58)

            VStack(alignment: .leading, spacing: 4) {
                Text(concept.japaneseName)
                    .font(.system(size: 19, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
                Text(concept.englishName)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
                Text(concept.shortDefinitionJP)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.68))
                    .lineLimit(2)
            }
            Spacer(minLength: 2)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(KannyPalette.ink.opacity(0.4))
        }
        .padding(14)
        .kannyCardSurface()
    }
}
