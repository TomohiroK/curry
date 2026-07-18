import Foundation

/// A lightweight, content-facing identifier that prevents accidentally mixing
/// unrelated IDs while keeping JSON values human-readable.
struct Identifier<Kind: Sendable>: Codable, Hashable, Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
    let rawValue: String

    init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    init(stringLiteral value: String) {
        self.init(value)
    }

    var description: String {
        rawValue
    }

    static func == (lhs: Identifier<Kind>, rhs: Identifier<Kind>) -> Bool {
        lhs.rawValue == rhs.rawValue
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(rawValue)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Content identifiers must not be empty."
            )
        }
        rawValue = value
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

enum TacticalCardIDKind: Sendable {}
enum DefensivePatternIDKind: Sendable {}
enum FormationIDKind: Sendable {}
enum SituationIDKind: Sendable {}
enum MovementSequenceIDKind: Sendable {}
enum GlossaryEntryIDKind: Sendable {}
enum ExplanationFactIDKind: Sendable {}
enum TacticalTagKind: Sendable {}
enum ContentPackIDKind: Sendable {}
enum AssetIDKind: Sendable {}

typealias TacticalCardID = Identifier<TacticalCardIDKind>
typealias DefensivePatternID = Identifier<DefensivePatternIDKind>
typealias FormationID = Identifier<FormationIDKind>
typealias SituationID = Identifier<SituationIDKind>
typealias MovementSequenceID = Identifier<MovementSequenceIDKind>
typealias GlossaryEntryID = Identifier<GlossaryEntryIDKind>
typealias ExplanationFactID = Identifier<ExplanationFactIDKind>
typealias TacticalTag = Identifier<TacticalTagKind>
typealias ContentPackID = Identifier<ContentPackIDKind>
typealias AssetID = Identifier<AssetIDKind>

struct SemanticVersion: Codable, Comparable, Hashable, Sendable, CustomStringConvertible {
    let major: Int
    let minor: Int
    let patch: Int

    init(major: Int, minor: Int, patch: Int) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    init(parsing value: String) throws {
        let components = value.split(separator: ".", omittingEmptySubsequences: false)
        guard components.count == 3,
              let major = Int(components[0]),
              let minor = Int(components[1]),
              let patch = Int(components[2]),
              major >= 0,
              minor >= 0,
              patch >= 0 else {
            throw SemanticVersionError.invalidFormat(value)
        }
        self.init(major: major, minor: minor, patch: patch)
    }

    var description: String {
        "\(major).\(minor).\(patch)"
    }

    static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        try self.init(parsing: container.decode(String.self))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }
}

enum SemanticVersionError: Error, Equatable, Sendable {
    case invalidFormat(String)
}
