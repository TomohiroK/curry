# Kanny Coach — Implementation Decisions

## First playable build

- The first playable build implements a deterministic, offline, three-situation possession: `initial` → `backdoorAdvantage` → `relocateWindow` → Kanny shot.
- The same offensive situations are used for every difficulty. Difficulty changes defensive opening patterns and the severity of prediction and compatibility penalties.
- The bundled JSON content is the static source of truth. SwiftData holds only local player progress, preferences, and installed-pack metadata.
- The reference image informs only the compact, warm chibi visual direction. No reference-image pixels, names, numbers, logos, or team marks are included in the app.

## Conservative tactical assumptions

- Top Lock anticipates the Pin Down route. A Backdoor is the best initial counter because the defender denies the high route.
- After the Backdoor, Relocate is the best continuation; Kanny’s terminal catch-and-shoot occurs only after the third situation.
- A positionally incompatible Ball Screen from the initial off-ball corner state is intentionally available as the poor fifth choice and is rejected or penalized by the engine.
- Exact prediction weights and shot percentages are not invented for the MVP. They are represented as deterministic content rules and marked for basketball-coach review before content expansion.

## Open review items

- Validate detailed defensive-responsibility language and expanded card rankings with a qualified basketball coach or analyst.
- Define downloadable-pack signing and transport policy before enabling remote pack downloads. The MVP verifies an already-downloaded pack locally and remains fully offline.
