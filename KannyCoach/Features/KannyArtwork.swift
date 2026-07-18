import SpriteKit
import SwiftUI
import UIKit

enum KannyArtwork {
    private static let generatedAssetsSubdirectory = "Assets/Generated"

    static func image(named name: String) -> UIImage? {
        if let url = Bundle.main.url(
            forResource: name,
            withExtension: "png",
            subdirectory: generatedAssetsSubdirectory
        ), let image = UIImage(contentsOfFile: url.path) {
            return image
        }

        return UIImage(named: name)
    }

    static func texture(named name: String) -> SKTexture? {
        guard let image = image(named: name) else { return nil }
        return SKTexture(image: image)
    }
}

struct KannyArtworkImage: View {
    let name: String
    let contentMode: ContentMode

    init(_ name: String, contentMode: ContentMode = .fit) {
        self.name = name
        self.contentMode = contentMode
    }

    var body: some View {
        Group {
            if let image = KannyArtwork.image(named: name) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            }
        }
    }
}
