# Kanny Coach

An offline-first iOS tactical learning game. The player reads a finite half-court situation, opens five deterministic tactical cards, and tries to create a Kanny shot before the live shot clock expires.

## First playable build

- SwiftUI shell with a landscape, court-dominant gameplay screen.
- SpriteKit half court, player nodes, and an independent ball node.
- One multi-step possession chain with hidden NPC prediction and Easy / Normal / Hard behavior.
- Bundled JSON tactical content and local SwiftData progress.
- Possession review, offense lab, defense lab, and glossary.

## Validate

Open `KannyCoach.xcodeproj` in Xcode 26.3 or later, select an iOS Simulator, and run the `KannyCoach` scheme. Run the same scheme’s tests to validate the rule engine and content.

The app has no runtime network dependency; the bundled core scenario is playable offline.
