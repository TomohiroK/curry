import Foundation
import SwiftUI

struct KannyCoachRootView: View {
    @State private var store: GameStore
    @State private var destination: RootDestination = .home
    @State private var showsLearningMenu = false
    @State private var playSessionID = UUID()

    init() {
        _store = State(initialValue: GameStore(
            difficulty: KannyLaunchConfiguration.initialDifficulty,
            defenseStageStartIndexPicker: KannyLaunchConfiguration.defenseStageStartIndexPicker
        ))
    }

    var body: some View {
        GeometryReader { geometry in
            if geometry.size.height > geometry.size.width {
                LandscapePromptView()
            } else {
                ZStack(alignment: .bottom) {
                    destinationView
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if destination != .home && destination != .play && destination != .defenseLab {
                        RootTabBar(selection: $destination)
                            .padding(.horizontal, 12)
                            .padding(.bottom, 8)
                    }
                }
                .sheet(isPresented: $showsLearningMenu) {
                    LearningMenuSheet { selected in
                        showsLearningMenu = false
                        destination = selected
                    }
                    .presentationDetents([.height(330)])
                }
            }
        }
    }

    @ViewBuilder
    private var destinationView: some View {
        switch destination {
        case .home:
            KannyHomeView(
                store: store,
                onStartGame: {
                    store.startNewGame()
                    // The pre-game spotlight owns local presentation state. Give every Home -> Play
                    // transition a new identity so a dismissed cover cannot be reused as a blank court.
                    playSessionID = UUID()
                    destination = .play
                },
                onOpenOffenseLab: {
                    destination = .offenseLab
                },
                onOpenDefenseLab: {
                    destination = .defenseLab
                },
                onOpenGlossary: {
                    destination = .glossary
                },
                onOpenSettings: {
                    destination = .settings
                }
            )
        case .play:
            KannyMainGameView(
                store: store,
                onShowLearningMenu: {
                    showsLearningMenu = true
                },
                onGoHome: {
                    destination = .home
                }
            )
            .id(playSessionID)
        case .offenseLab:
            OffenseLabView(concepts: store.offenseLabConcepts) {
                destination = .play
            }
            .safeAreaPadding(.bottom, 58)
        case .defenseLab:
            DefenseLabView(
                concepts: store.defenseLabConcepts,
                content: store.defenseLabContent,
                onStartPractice: {
                    destination = .play
                },
                onBack: {
                    destination = .play
                }
            )
        case .glossary:
            GlossaryView(concepts: store.glossaryConcepts, recentlyEncounteredIDs: store.encounteredGlossaryIDs) {
                destination = .play
            }
            .safeAreaPadding(.bottom, 58)
        case .settings:
            SettingsView {
                destination = .contentPacks
            }
            .safeAreaPadding(.bottom, 58)
        case .contentPacks:
            NavigationStack {
                ContentPacksView()
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button(L10n.string("common.back", fallback: "戻る")) {
                                destination = .settings
                            }
                        }
                    }
            }
            .safeAreaPadding(.bottom, 58)
        }
    }
}

private enum KannyLaunchConfiguration {
    private static let difficultyArgument = "-KannyUITestDifficulty"
    private static let stageStartIndexArgument = "-KannyUITestStageStartIndex"
    private static let stageStartIndicesArgument = "-KannyUITestStageStartIndices"

    static var initialDifficulty: Difficulty {
        let arguments = ProcessInfo.processInfo.arguments
        guard let argumentIndex = arguments.firstIndex(of: difficultyArgument),
              arguments.indices.contains(argumentIndex + 1),
              let difficulty = Difficulty(rawValue: arguments[argumentIndex + 1]) else {
            return .normal
        }
        return difficulty
    }

    /// UI tests pin only the random draw index. Production has no launch value and
    /// therefore uses GameStore's independent random draw on every stage start.
    static var defenseStageStartIndexPicker: (Int) -> Int {
        let arguments = ProcessInfo.processInfo.arguments
        if let argumentIndex = arguments.firstIndex(of: stageStartIndicesArgument),
           arguments.indices.contains(argumentIndex + 1) {
            let values = arguments[argumentIndex + 1]
                .split(separator: ",")
                .compactMap { Int($0) }
            if !values.isEmpty {
                let sequence = LaunchStageStartIndexSequence(values)
                return { upperBound in sequence.next(upperBound) }
            }
        }
        guard let argumentIndex = arguments.firstIndex(of: stageStartIndexArgument),
              arguments.indices.contains(argumentIndex + 1),
              let fixedIndex = Int(arguments[argumentIndex + 1]) else {
            return { upperBound in Int.random(in: 0..<upperBound) }
        }
        return { _ in fixedIndex }
    }
}

private final class LaunchStageStartIndexSequence {
    private var values: [Int]

    init(_ values: [Int]) {
        self.values = values
    }

    func next(_ upperBound: Int) -> Int {
        guard !values.isEmpty else { return 0 }
        return min(max(0, values.removeFirst()), upperBound - 1)
    }
}

private enum RootDestination: String, CaseIterable, Identifiable {
    case home
    case play
    case offenseLab
    case defenseLab
    case glossary
    case settings
    case contentPacks

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: "ホーム"
        case .play: L10n.play
        case .offenseLab: L10n.offenseLab
        case .defenseLab: L10n.defenseLab
        case .glossary: L10n.glossary
        case .settings: L10n.settings
        case .contentPacks: KannyStrings.contentPacks
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house.fill"
        case .play: "play.fill"
        case .offenseLab: "arrow.triangle.turn.up.right.diamond.fill"
        case .defenseLab: "shield.fill"
        case .glossary: "text.book.closed.fill"
        case .settings: "gearshape.fill"
        case .contentPacks: "shippingbox.fill"
        }
    }
}

private struct RootTabBar: View {
    @Binding var selection: RootDestination

    private let destinations: [RootDestination] = [.home, .play, .offenseLab, .defenseLab, .glossary, .settings]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(destinations) { destination in
                Button {
                    selection = destination
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: destination.systemImage)
                            .font(.system(size: 14, weight: .bold))
                        Text(destination.title)
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .foregroundStyle(selection == destination ? .white : KannyPalette.ink.opacity(0.65))
                    .frame(maxWidth: .infinity, minHeight: 45)
                    .background(selection == destination ? KannyPalette.teal : .clear, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(destination.title)
            }
        }
        .padding(5)
        .background(.white.opacity(0.96), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(KannyPalette.line, lineWidth: 1)
        }
        .shadow(color: KannyPalette.ink.opacity(0.11), radius: 11, y: 5)
    }
}

private struct LearningMenuSheet: View {
    let onSelect: (RootDestination) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            KannySectionHeader(
                eyebrow: L10n.string("menu.eyebrow", fallback: "KANNY COACH"),
                title: L10n.string("menu.title", fallback: "学習メニュー"),
                subtitle: L10n.string("menu.subtitle", fallback: "コートで得た気づきを、用語と動きで深めよう。")
            )
            HStack(spacing: 10) {
                MenuTile(destination: .offenseLab, accent: KannyPalette.teal, onSelect: onSelect)
                MenuTile(destination: .defenseLab, accent: KannyPalette.coral, onSelect: onSelect)
                MenuTile(destination: .glossary, accent: KannyPalette.gold, onSelect: onSelect)
                MenuTile(destination: .settings, accent: KannyPalette.ink, onSelect: onSelect)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(KannyPalette.paper.ignoresSafeArea())
    }
}

private struct MenuTile: View {
    let destination: RootDestination
    let accent: Color
    let onSelect: (RootDestination) -> Void

    var body: some View {
        Button {
            onSelect(destination)
        } label: {
            VStack(spacing: 8) {
                Image(systemName: destination.systemImage)
                    .font(.system(size: 22, weight: .bold))
                Text(destination.title)
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(accent)
            .frame(maxWidth: .infinity, minHeight: 96)
            .background(accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct LandscapePromptView: View {
    var body: some View {
        VStack(spacing: 15) {
            Image(systemName: "rotate.right.fill")
                .font(.system(size: 42, weight: .bold))
                .foregroundStyle(KannyPalette.teal)
            Text(L10n.string("orientation.title", fallback: "横向きでプレイ"))
                .font(.system(size: 26, weight: .black, design: .rounded))
                .foregroundStyle(KannyPalette.ink)
            Text(L10n.string("orientation.detail", fallback: "コート全体と5つのカードを見やすくするため、端末を横向きにしてください。"))
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(KannyPalette.ink.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 34)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(KannyPalette.paper.ignoresSafeArea())
    }
}
