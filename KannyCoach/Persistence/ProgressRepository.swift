import Foundation
import SwiftData

enum ProgressRepositoryError: LocalizedError {
    case invalidPayload

    var errorDescription: String? {
        switch self {
        case .invalidPayload:
            "保存データを読み込めませんでした。"
        }
    }
}

@MainActor
final class ProgressRepository {
    private let modelContext: ModelContext
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func loadOrCreateProgress() throws -> PlayerProgress {
        var descriptor = FetchDescriptor<PlayerProgress>()
        descriptor.fetchLimit = 1

        if let progress = try modelContext.fetch(descriptor).first {
            return progress
        }

        let progress = PlayerProgress()
        modelContext.insert(progress)
        try modelContext.save()
        return progress
    }

    func saveSettings(
        progress: PlayerProgress,
        difficulty: PlayerDifficultyPreference,
        reducedMotionEnabled: Bool,
        soundEnabled: Bool,
        hapticsEnabled: Bool
    ) throws {
        progress.preferredDifficulty = difficulty
        progress.reducedMotionEnabled = reducedMotionEnabled
        progress.soundEnabled = soundEnabled
        progress.hapticsEnabled = hapticsEnabled
        progress.touch()
        try modelContext.save()
    }

    func recordDecision(_ record: DecisionHistoryRecord, for progress: PlayerProgress) throws {
        var records: [DecisionHistoryRecord] = try decode(progress.decisionHistoryData) ?? []
        records.append(record)
        progress.decisionHistoryData = try encode(records)

        var cardIDs: [String] = try decode(progress.frequentlyUsedCardIDsData) ?? []
        cardIDs.append(record.cardID)
        progress.frequentlyUsedCardIDsData = try encode(cardIDs)
        progress.touch()
        try modelContext.save()
    }

    func recordMissionScore(_ record: MissionScoreRecord, for progress: PlayerProgress) throws {
        var records: [MissionScoreRecord] = try decode(progress.bestScoresData) ?? []
        records.append(record)
        progress.bestScoresData = try encode(records)

        var missionIDs: Set<String> = try decode(progress.completedMissionIDsData) ?? []
        missionIDs.insert(record.missionID)
        progress.completedMissionIDsData = try encode(missionIDs)
        progress.touch()
        try modelContext.save()
    }

    func markTermsEncountered(_ termIDs: Set<String>, for progress: PlayerProgress) throws {
        var encountered: Set<String> = try decode(progress.encounteredTermIDsData) ?? []
        encountered.formUnion(termIDs)
        progress.encounteredTermIDsData = try encode(encountered)
        progress.touch()
        try modelContext.save()
    }

    func installedPacks() throws -> [InstalledContentPack] {
        try modelContext.fetch(FetchDescriptor<InstalledContentPack>())
            .sorted { $0.installedAt > $1.installedAt }
    }

    func registerInstalledPack(_ metadata: InstalledPackMetadata) throws {
        let packs = try modelContext.fetch(FetchDescriptor<InstalledContentPack>())
        if let existing = packs.first(where: { $0.packID == metadata.packID }) {
            existing.version = metadata.version
            existing.displayNameJP = metadata.displayNameJP
            existing.installedAt = metadata.installedAt
            existing.manifestChecksum = metadata.manifestChecksum
            existing.localDirectoryPath = metadata.localDirectoryPath
            existing.isEnabled = metadata.isEnabled
            existing.engineCompatibilityRange = metadata.engineCompatibilityRange
        } else {
            modelContext.insert(
                InstalledContentPack(
                    packID: metadata.packID,
                    version: metadata.version,
                    displayNameJP: metadata.displayNameJP,
                    installedAt: metadata.installedAt,
                    manifestChecksum: metadata.manifestChecksum,
                    localDirectoryPath: metadata.localDirectoryPath,
                    isEnabled: metadata.isEnabled,
                    engineCompatibilityRange: metadata.engineCompatibilityRange
                )
            )
        }
        try modelContext.save()
    }

    func setPackEnabled(_ pack: InstalledContentPack, enabled: Bool) throws {
        pack.isEnabled = enabled
        try modelContext.save()
    }

    private func encode<Value: Encodable>(_ value: Value) throws -> Data {
        do {
            return try encoder.encode(value)
        } catch {
            throw ProgressRepositoryError.invalidPayload
        }
    }

    private func decode<Value: Decodable>(_ data: Data) throws -> Value? {
        guard !data.isEmpty else { return nil }
        do {
            return try decoder.decode(Value.self, from: data)
        } catch {
            throw ProgressRepositoryError.invalidPayload
        }
    }
}
