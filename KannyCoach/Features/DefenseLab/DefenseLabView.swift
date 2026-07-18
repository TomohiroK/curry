import SwiftUI

struct DefenseLabView: View {
    let concepts: [LearningConcept]
    let onStartPractice: () -> Void

    init(concepts: [LearningConcept] = LearningCatalog.defense, onStartPractice: @escaping () -> Void) {
        self.concepts = concepts
        self.onStartPractice = onStartPractice
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    KannySectionHeader(
                        eyebrow: L10n.string("lab.defense.eyebrow", fallback: "DEFENSE LAB"),
                        title: L10n.string("lab.defense.title", fallback: "守備を学ぶ"),
                        subtitle: L10n.string("lab.defense.subtitle", fallback: "守備が何を守り、何を譲るかを読み解こう。")
                    )

                    ForEach(concepts) { concept in
                        NavigationLink(value: concept) {
                            LearningConceptRow(concept: concept, accent: KannyPalette.coral)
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
