import Foundation
import SwiftData

/// Mutable, device-local progress. Static tactical definitions intentionally stay outside SwiftData.
@Model
final class PlayerProgress {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var preferredDifficultyRawValue: String
    var completedMissionIDsData: Data
    var bestScoresData: Data
    var decisionHistoryData: Data
    var encounteredTermIDsData: Data
    var frequentlyUsedCardIDsData: Data
    var reducedMotionEnabled: Bool
    var soundEnabled: Bool
    var hapticsEnabled: Bool

    init(
        id: UUID = UUID(),
        createdAt: Date = .now,
        updatedAt: Date = .now,
        preferredDifficultyRawValue: String = PlayerDifficultyPreference.normal.rawValue,
        completedMissionIDsData: Data = Data(),
        bestScoresData: Data = Data(),
        decisionHistoryData: Data = Data(),
        encounteredTermIDsData: Data = Data(),
        frequentlyUsedCardIDsData: Data = Data(),
        reducedMotionEnabled: Bool = false,
        soundEnabled: Bool = true,
        hapticsEnabled: Bool = true
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.preferredDifficultyRawValue = preferredDifficultyRawValue
        self.completedMissionIDsData = completedMissionIDsData
        self.bestScoresData = bestScoresData
        self.decisionHistoryData = decisionHistoryData
        self.encounteredTermIDsData = encounteredTermIDsData
        self.frequentlyUsedCardIDsData = frequentlyUsedCardIDsData
        self.reducedMotionEnabled = reducedMotionEnabled
        self.soundEnabled = soundEnabled
        self.hapticsEnabled = hapticsEnabled
    }

    var preferredDifficulty: PlayerDifficultyPreference {
        get { PlayerDifficultyPreference(rawValue: preferredDifficultyRawValue) ?? .normal }
        set {
            preferredDifficultyRawValue = newValue.rawValue
            touch()
        }
    }

    func touch(now: Date = .now) {
        updatedAt = now
    }
}

enum PlayerDifficultyPreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case easy
    case normal
    case hard

    var id: String { rawValue }

    var displayNameJP: String {
        switch self {
        case .easy: "イージー"
        case .normal: "ノーマル"
        case .hard: "ハード"
        }
    }
}

struct MissionScoreRecord: Codable, Hashable, Sendable, Identifiable {
    let id: UUID
    let missionID: String
    let score: Int
    let completedAt: Date

    init(id: UUID = UUID(), missionID: String, score: Int, completedAt: Date = .now) {
        self.id = id
        self.missionID = missionID
        self.score = score
        self.completedAt = completedAt
    }
}

struct DecisionHistoryRecord: Codable, Hashable, Sendable, Identifiable {
    let id: UUID
    let missionID: String
    let situationID: String
    let cardID: String
    let difficultyRawValue: String
    let decisionDuration: TimeInterval
    let recordedAt: Date

    init(
        id: UUID = UUID(),
        missionID: String,
        situationID: String,
        cardID: String,
        difficultyRawValue: String,
        decisionDuration: TimeInterval,
        recordedAt: Date = .now
    ) {
        self.id = id
        self.missionID = missionID
        self.situationID = situationID
        self.cardID = cardID
        self.difficultyRawValue = difficultyRawValue
        self.decisionDuration = decisionDuration
        self.recordedAt = recordedAt
    }
}
