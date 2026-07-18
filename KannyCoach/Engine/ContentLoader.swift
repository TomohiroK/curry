import Foundation

#if canImport(CryptoKit)
import CryptoKit
#endif

enum ContentLoaderError: Error, Equatable, Sendable {
    case resourceNotFound(String)
    case checksumVerificationUnavailable
}

struct ContentLoader: Sendable {
    let validator: ContentValidator

    init(validator: ContentValidator = ContentValidator()) {
        self.validator = validator
    }

    func load(from url: URL) throws -> ScenarioContent {
        let data = try Data(contentsOf: url)
        let content = try JSONDecoder().decode(ScenarioContent.self, from: data)
        let checksum = try checksumIfRequired(for: content, data: data)
        try validator.validate(content, payloadChecksum: checksum)
        return content
    }

    func loadBundledCore(from bundle: Bundle = .main) throws -> ScenarioContent {
        let resourceURL = bundle.url(
            forResource: "core_scenario",
            withExtension: "json",
            subdirectory: "Content/Core"
        ) ?? bundle.url(forResource: "core_scenario", withExtension: "json")
        guard let resourceURL else {
            throw ContentLoaderError.resourceNotFound("Content/Core/core_scenario.json")
        }
        return try load(from: resourceURL)
    }

    private func checksumIfRequired(for content: ScenarioContent, data: Data) throws -> String? {
        guard content.manifest.payloadChecksumSHA256 != nil else { return nil }
#if canImport(CryptoKit)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
#else
        throw ContentLoaderError.checksumVerificationUnavailable
#endif
    }
}
