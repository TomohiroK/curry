import SwiftUI

struct GlossaryView: View {
    let concepts: [LearningConcept]
    let recentlyEncounteredIDs: Set<String>
    let onStartPractice: () -> Void

    @State private var query = ""
    @State private var filter: GlossaryFilter = .all
    @State private var kanaGroup: String? = nil

    init(
        concepts: [LearningConcept] = LearningCatalog.glossary,
        recentlyEncounteredIDs: Set<String> = [],
        onStartPractice: @escaping () -> Void
    ) {
        self.concepts = concepts
        self.recentlyEncounteredIDs = recentlyEncounteredIDs
        self.onStartPractice = onStartPractice
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    KannySectionHeader(
                        eyebrow: L10n.string("glossary.eyebrow", fallback: "GLOSSARY"),
                        title: L10n.string("glossary.title", fallback: "用語集"),
                        subtitle: L10n.string("glossary.subtitle", fallback: "ゲームで出会った戦術用語を、動きと一緒に確認しよう。")
                    )

                    filterBar
                    kanaIndex

                    if filteredConcepts.isEmpty {
                        ContentUnavailableView(
                            KannyStrings.noResults,
                            systemImage: "text.magnifyingglass",
                            description: Text(L10n.string("glossary.emptyDescription", fallback: "検索語やフィルターを変更してください。"))
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 36)
                    } else {
                        LazyVStack(spacing: 11) {
                            ForEach(filteredConcepts) { concept in
                                NavigationLink(value: concept) {
                                    GlossaryRow(concept: concept, wasEncountered: recentlyEncounteredIDs.contains(concept.id))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(KannyPalette.paper.ignoresSafeArea())
            .navigationDestination(for: LearningConcept.self) { concept in
                LearningConceptDetailView(concept: concept, onStartPractice: onStartPractice)
            }
        }
        .searchable(text: $query, prompt: L10n.string("glossary.search", fallback: "用語を検索"))
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(GlossaryFilter.allCases) { item in
                    Button {
                        filter = item
                    } label: {
                        Text(item.displayName)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(filter == item ? .white : KannyPalette.ink.opacity(0.7))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 9)
                            .background(filter == item ? KannyPalette.teal : .white, in: Capsule())
                            .overlay {
                                Capsule().stroke(KannyPalette.line, lineWidth: filter == item ? 0 : 1)
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var kanaIndex: some View {
        HStack(spacing: 7) {
            ForEach(["ア", "カ", "サ", "タ", "ハ", "ラ"], id: \.self) { item in
                Button {
                    kanaGroup = kanaGroup == item ? nil : item
                } label: {
                    Text(item)
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(kanaGroup == item ? .white : KannyPalette.teal)
                        .frame(width: 33, height: 32)
                        .background(kanaGroup == item ? KannyPalette.teal : KannyPalette.tealSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            Spacer()
            Text(L10n.string("glossary.kana", fallback: "かな"))
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(KannyPalette.ink.opacity(0.5))
        }
    }

    private var filteredConcepts: [LearningConcept] {
        concepts.filter { concept in
            let matchesQuery = query.isEmpty || concept.japaneseName.localizedCaseInsensitiveContains(query) || concept.englishName.localizedCaseInsensitiveContains(query)
            let matchesKana = kanaGroup == nil || concept.kanaGroup == kanaGroup
            let matchesFilter: Bool
            switch filter {
            case .all:
                matchesFilter = true
            case .recent:
                matchesFilter = recentlyEncounteredIDs.contains(concept.id)
            case .offense:
                matchesFilter = concept.kind == .offense || concept.kind == .screen || concept.kind == .cut
            case .defense:
                matchesFilter = concept.kind == .defense || concept.kind == .help || concept.kind == .rotation
            case let .kind(kind):
                matchesFilter = concept.kind == kind
            }
            return matchesQuery && matchesKana && matchesFilter
        }
    }
}

private enum GlossaryFilter: Hashable, CaseIterable, Identifiable {
    case all
    case recent
    case offense
    case defense
    case kind(LearningConceptKind)

    static let allCases: [GlossaryFilter] = [.all, .recent, .offense, .defense, .kind(.screen), .kind(.cut), .kind(.help), .kind(.rotation)]

    var id: String {
        switch self {
        case .all: "all"
        case .recent: "recent"
        case .offense: "offense"
        case .defense: "defense"
        case let .kind(kind): kind.rawValue
        }
    }

    var displayName: String {
        switch self {
        case .all: L10n.string("glossary.filter.all", fallback: "すべて")
        case .recent: KannyStrings.recent
        case .offense: L10n.string("glossary.filter.offense", fallback: "攻撃")
        case .defense: L10n.string("glossary.filter.defense", fallback: "守備")
        case let .kind(kind): kind.displayNameJP
        }
    }
}

private struct GlossaryRow: View {
    let concept: LearningConcept
    let wasEncountered: Bool

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: concept.kind == .defense || concept.kind == .help || concept.kind == .rotation ? "shield.fill" : "figure.basketball")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(concept.kind == .defense || concept.kind == .help || concept.kind == .rotation ? KannyPalette.coral : KannyPalette.teal)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text(concept.japaneseName)
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundStyle(KannyPalette.ink)
                    if wasEncountered {
                        Image(systemName: "bookmark.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(KannyPalette.gold)
                    }
                }
                Text(concept.englishName)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.58))
                Text(concept.shortDefinitionJP)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.72))
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(KannyPalette.ink.opacity(0.35))
        }
        .padding(14)
        .kannyCardSurface()
    }
}
