import Foundation

struct ContentPackManifest: Codable, Hashable, Sendable, Identifiable {
    let packID: String
    let version: String
    let displayNameJP: String
    let engineCompatibilityRange: String
    let manifestChecksum: String
    let files: [ContentPackFileChecksum]

    var id: String { packID }
}

struct ContentPackFileChecksum: Codable, Hashable, Sendable, Identifiable {
    let relativePath: String
    let sha256: String
    let required: Bool

    var id: String { relativePath }
}

struct ContentPackCandidate: Sendable {
    let directoryURL: URL
    let manifest: ContentPackManifest

    init(directoryURL: URL, manifest: ContentPackManifest) {
        self.directoryURL = directoryURL
        self.manifest = manifest
    }
}

struct ContentPackValidationReport: Sendable, Equatable {
    let packID: String
    let isValid: Bool
    let checkedAt: Date
    let issues: [ContentPackValidationIssue]

    init(
        packID: String,
        isValid: Bool,
        checkedAt: Date = .now,
        issues: [ContentPackValidationIssue] = []
    ) {
        self.packID = packID
        self.isValid = isValid
        self.checkedAt = checkedAt
        self.issues = issues
    }
}

enum ContentPackValidationIssue: Error, Equatable, Sendable, LocalizedError {
    case missingManifest
    case unsupportedEngineVersion(required: String)
    case duplicateIdentifier(String)
    case missingRequiredFile(String)
    case checksumMismatch(String)
    case invalidChoiceSet(String)
    case missingReference(String)
    case invalidTransition(String)
    case invalidDefensiveVariant(String)

    var errorDescription: String? {
        switch self {
        case .missingManifest:
            "manifest.json が見つかりません。"
        case let .unsupportedEngineVersion(required):
            "このコンテンツパックにはエンジン (required) が必要です。"
        case let .duplicateIdentifier(identifier):
            "ID が重複しています: (identifier)"
        case let .missingRequiredFile(path):
            "必須ファイルがありません: (path)"
        case let .checksumMismatch(path):
            "チェックサムが一致しません: (path)"
        case let .invalidChoiceSet(situationID):
            "局面 (situationID) のカード数または内容が不正です。"
        case let .missingReference(reference):
            "参照先が見つかりません: (reference)"
        case let .invalidTransition(transition):
            "局面遷移が不正です: (transition)"
        case let .invalidDefensiveVariant(patternID):
            "守備バリアントが不正です: (patternID)"
        }
    }
}

/// Engine-owned validation can conform here without coupling SwiftData or UI to tactical schemas.
protocol ContentPackValidating: Sendable {
    func validate(_ candidate: ContentPackCandidate) async throws -> ContentPackValidationReport
}

@MainActor
protocol ContentPackInstalling {
    func install(_ candidate: ContentPackCandidate) async throws -> InstalledPackMetadata
}
