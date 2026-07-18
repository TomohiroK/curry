import Foundation
import SwiftData

/// Registry metadata for a verified pack that remains usable without a network connection.
@Model
final class InstalledContentPack {
    @Attribute(.unique) var packID: String
    var version: String
    var displayNameJP: String
    var installedAt: Date
    var manifestChecksum: String
    var localDirectoryPath: String
    var isEnabled: Bool
    var engineCompatibilityRange: String

    init(
        packID: String,
        version: String,
        displayNameJP: String,
        installedAt: Date = .now,
        manifestChecksum: String,
        localDirectoryPath: String,
        isEnabled: Bool = true,
        engineCompatibilityRange: String
    ) {
        self.packID = packID
        self.version = version
        self.displayNameJP = displayNameJP
        self.installedAt = installedAt
        self.manifestChecksum = manifestChecksum
        self.localDirectoryPath = localDirectoryPath
        self.isEnabled = isEnabled
        self.engineCompatibilityRange = engineCompatibilityRange
    }
}

struct InstalledPackMetadata: Hashable, Sendable, Identifiable {
    let packID: String
    let version: String
    let displayNameJP: String
    let installedAt: Date
    let manifestChecksum: String
    let localDirectoryPath: String
    let isEnabled: Bool
    let engineCompatibilityRange: String

    var id: String { packID }

    init(pack: InstalledContentPack) {
        packID = pack.packID
        version = pack.version
        displayNameJP = pack.displayNameJP
        installedAt = pack.installedAt
        manifestChecksum = pack.manifestChecksum
        localDirectoryPath = pack.localDirectoryPath
        isEnabled = pack.isEnabled
        engineCompatibilityRange = pack.engineCompatibilityRange
    }
}
