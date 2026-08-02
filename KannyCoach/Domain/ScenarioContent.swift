import Foundation

struct ContentManifest: Codable, Equatable, Sendable {
    let contentID: ContentPackID
    let schemaVersion: Int
    let minimumEngineVersion: SemanticVersion
    let maximumEngineVersion: SemanticVersion
    let assetIDs: [AssetID]
    let payloadChecksumSHA256: String?

    func supports(engineVersion: SemanticVersion) -> Bool {
        minimumEngineVersion <= engineVersion && engineVersion <= maximumEngineVersion
    }
}

struct ExplanationFact: Codable, Equatable, Sendable, Identifiable {
    let id: ExplanationFactID
    let textJP: String
    let textEN: String
}

/// An authored, difficulty-specific entry point for a new defense stage.
/// The selector randomizes only among these verified situation/pattern pairs.
struct DefenseStageStart: Codable, Equatable, Sendable, Identifiable {
    let id: String
    let difficulty: Difficulty
    let situationID: SituationID
    let defensivePatternID: DefensivePatternID
    let startingShotClock: TimeInterval
}

struct ScenarioContent: Codable, Equatable, Sendable {
    let manifest: ContentManifest
    let scenarioID: String
    let displayNameJP: String
    let displayNameEN: String
    let initialSituationID: SituationID
    let formations: [FormationDefinition]
    let cards: [TacticalCardDefinition]
    let defensivePatterns: [DefensivePatternDefinition]
    let defenseStageStarts: [DefenseStageStart]
    let situations: [SituationDefinition]
    let timelines: [MovementTimeline]
    let glossaryEntries: [GlossaryEntry]
    let explanationFacts: [ExplanationFact]
    let overrides: [SituationOverride]

    func formation(withID id: FormationID) -> FormationDefinition? {
        formations.first(where: { $0.id == id })
    }

    func card(withID id: TacticalCardID) -> TacticalCardDefinition? {
        cards.first(where: { $0.id == id })
    }

    func defensivePattern(withID id: DefensivePatternID) -> DefensivePatternDefinition? {
        defensivePatterns.first(where: { $0.id == id })
    }

    func defenseStageStarts(for difficulty: Difficulty) -> [DefenseStageStart] {
        defenseStageStarts.filter { $0.difficulty == difficulty }
    }

    func situation(withID id: SituationID) -> SituationDefinition? {
        situations.first(where: { $0.id == id })
    }

    func timeline(withID id: MovementSequenceID) -> MovementTimeline? {
        timelines.first(where: { $0.id == id })
    }

    func glossaryEntry(withID id: GlossaryEntryID) -> GlossaryEntry? {
        glossaryEntries.first(where: { $0.id == id })
    }

    func explanationFact(withID id: ExplanationFactID) -> ExplanationFact? {
        explanationFacts.first(where: { $0.id == id })
    }
}

extension ScenarioContent {
    static let currentEngineVersion = SemanticVersion(major: 1, minor: 0, patch: 0)
}
