# Kanny Coach Visual Redesign QA

## Comparison target

### Main tactical game

- Current product direction: the live game is limited to the court situation and a large tactical-choice popup. Persistent HUD, rails, action history, replay controls, character panels, and the bottom card deck are intentionally excluded.
- Popup evidence: `/private/tmp/kannycoach-minimal-popup-landscape.png`
- Result evidence: `/private/tmp/kannycoach-minimal-outcome-landscape.png`
- Next-action prompt evidence: `/private/tmp/kannycoach-minimal-next-action-final-landscape.png`
- State: the court is full-frame with only a compact current-situation label and a safety menu. Five tactics appear together in a 90% width popup; choosing one returns attention to a central, large two-axis result (`選択の判定` and `コートの状況`).

### Defense template library

- Source visual truth: `/Users/tomohirok/Downloads/97fa6532-af15-4c29-a78c-f2371f6e02ce.png`
- Rendered implementation: `/private/tmp/kannycoach-defense-v9.png`
- Full-view comparison evidence: `/private/tmp/kanny-defense-qa-comparison-v3.png`
- Focused hero comparison evidence: `/private/tmp/kanny-defense-focus-v3.png`
- State: `TOP LOCK` selected. The initial setup, defensive intent, objective/strength/weakness/attack readout, counter-play card, template carousel, coach hint, legend, and practice call-to-action are visible.

### Pre-game position check and tutorial

- Kanny-position evidence: `/private/tmp/kannycoach-pregame-kanny-landscape.png`
- Ball-handler-position evidence: `/private/tmp/kannycoach-pregame-ball-handler-final-landscape.png`
- Both-players-and-start evidence: `/private/tmp/kannycoach-pregame-final-start-landscape.png`
- State: PLAY always opens this five-step check before cards are opened: Kanny, ball handler, how the two are connected by cards, how to read the result, then the explicit `ゲーム開始` action. The generic tutorial remains replayable from the game menu.

### Home screen

- Source visual truth: `/Users/tomohirok/Downloads/ChatGPT Image Jul 18, 2026, 01_43_23 PM.png`
- Rendered implementation: `/private/tmp/kannycoach-home-title-final.png`
- Full-view comparison evidence: `/private/tmp/kannycoach-home-title-comparison-final.png`
- Focused action-area comparison evidence: `/private/tmp/kannycoach-home-actions-comparison-final.png`
- State: fresh launch after the tutorial-complete flag is enabled. The profile, original Kanny squad hero, resource bar, two mission cards, gold PLAY CTA, three learning routes, recent-play tile, live tactical-card count, and bottom navigation are visible.
- Copy override: the home title is intentionally `カニーに打たせろ`, following the user correction; the reference's player name and `3P` title copy are not used.

## Viewport and validation state

- Device: iPhone 17 Pro simulator, landscape-only app. Captures are normalized to `2622 × 1206` physical pixels after the Simulator's raw portrait-oriented screenshot output.
- Primary paths checked: first launch into the new home screen; PLAY route to Kanny-only, ball-handler-only, and both-player pre-game states; large tactical popup; large action result; defense-library render; return path from the defense library; menu entry for replaying the generic tutorial.
- Build validation: `xcodebuild test -project KannyCoach.xcodeproj -scheme KannyCoach -destination 'platform=iOS Simulator,id=9529E58E-851A-428E-B7FB-3016E130E89E' -derivedDataPath /private/tmp/kannycoach-minimal-play CODE_SIGNING_ALLOWED=NO -quiet` completed successfully.
- Home validation: `xcodebuild test -project KannyCoach.xcodeproj -scheme KannyCoach -destination 'platform=iOS Simulator,id=9529E58E-851A-428E-B7FB-3016E130E89E' -derivedDataPath /private/tmp/kannycoach-home CODE_SIGNING_ALLOWED=NO -quiet` completed successfully.
- Pre-game and outcome validation: `xcodebuild test -project KannyCoach.xcodeproj -scheme KannyCoach -destination 'platform=iOS Simulator,id=9529E58E-851A-428E-B7FB-3016E130E89E' -derivedDataPath /private/tmp/kannycoach-pregame CODE_SIGNING_ALLOWED=NO -quiet` completed successfully. The focused regression test verifies that a best-ranked card can still report an actual worsened court state, so the UI must show both axes.

## Comparison history

1. **First tactical redesign** — earlier gameplay comparison found a light, presentation-board-like composition and sparse preview deck that did not match the dark, premium game reference.
   - Fix: rebuilt the gameplay surface around the black HUD, high-angle arena court, side rails, gold selected state, five distinct card assets, and a gold play call-to-action.
   - Post-fix evidence: `/private/tmp/kanny-main-qa-comparison-v3.png` and `/private/tmp/kanny-main-cards-focus-v3.png`.

2. **First defense-library redesign** — the earlier learning screen did not preserve the reference's three-column explanation, template carousel, lower coach panel, and practice CTA.
   - Fix: replaced it with the navy template encyclopedia composition, original setup/counter imagery, selected-template state, carousel, legend, coach hint, and direct route back to play.
   - Post-fix evidence: `/private/tmp/kanny-defense-qa-comparison-v2.png`.

3. **Compact landscape information-density pass** — [P2] the first phone-landscape defense render clipped the fourth explanation item and the counter rationale below the hero region.
   - Fix: shifted compact vertical space from the carousel/footer into the hero, compressed compact explanatory rows to one readable summary line, and capped the counter image height so the `攻撃の考え方` and `なぜ有効か？` sections stay in the visible hierarchy.
   - Post-fix evidence: `/private/tmp/kannycoach-defense-v9.png`, `/private/tmp/kanny-defense-qa-comparison-v3.png`, and `/private/tmp/kanny-defense-focus-v3.png`.

4. **Tutorial safe-area pass** — [P2] the full-screen tutorial left white landscape safe-area margins around its dark arena composition.
   - Fix: made the tutorial backdrop and its root surface ignore the safe area.
   - Post-fix evidence: `/private/tmp/kannycoach-tutorial-arena-v3-landscape.png`.

5. **Home vertical-flow pass** — [P2] the first compact-landscape home capture let the gold PLAY card render beyond its allocated frame, covering the two mission cards and the top of the learning tiles.
   - Fix: calculate the PLAY height from the action column's actual geometry and apply that fixed height before clipping the gold card.
   - Post-fix evidence: `/private/tmp/kannycoach-home-final.png`, `/private/tmp/kannycoach-home-comparison-final.png`, and `/private/tmp/kannycoach-home-actions-comparison-final.png`.

6. **Pre-game visibility and outcome pass** — [P1] the original pre-game overlay was behind the existing tutorial on a fresh route, and its bottom panel covered the highlighted players.
   - Fix: PLAY now always opens the pre-game check first and integrates the essential operation instructions before its final game-start action. The instructions and controls are anchored above the court, leaving the highlighted Kanny and ball handler unobscured. Each card resolution now separates `選択` quality from the resulting `局面` state with green/yellow/red feedback.
   - Post-fix evidence: `/private/tmp/kannycoach-pregame-kanny-landscape.png`, `/private/tmp/kannycoach-pregame-ball-handler-final-landscape.png`, and `/private/tmp/kannycoach-pregame-final-start-landscape.png`.

7. **Focused play-surface pass** — [P1] the first arena redesign kept too many supporting panels visible while the player should be reading the court and choosing a tactic.
   - Fix: removed the persistent HUD, side rails, character rail, history/replay controls, and bottom deck from the live surface. The court now fills the screen, and all five tactic choices open in a large modal. The next hand opens automatically after a non-terminal result; its modal uses the large `次のアクションを選択してください。` heading. The result itself is a large central panel, not a small banner.
   - Post-fix evidence: `/private/tmp/kannycoach-minimal-popup-landscape.png`, `/private/tmp/kannycoach-minimal-outcome-landscape.png`, and `/private/tmp/kannycoach-minimal-next-action-final-landscape.png`.

## Findings

- No actionable P0, P1, or P2 differences remain in the checked home, gameplay, defense-library, or tutorial states.

- [P3] The source defense board is a taller 3:2 presentation canvas, while the validated iPhone is an ultrawide landscape canvas. The compact counter panel preserves the rationale heading and core route image, but not the source's full multi-line explanatory paragraph above the carousel.
  - Location: `DefenseCounterCard` on an iPhone-landscape viewport.
  - Evidence: `/private/tmp/kanny-defense-qa-comparison-v3.png`.
  - Impact: the primary counter choice remains clear and usable; only secondary explanatory detail is condensed.
  - Follow-up: expose the full rationale in an expanded template detail state if a portrait/iPad detail mode is added.

## Fidelity surfaces

- **Fonts and typography:** Dense heavy display type is reserved for team names, timer, defense template names, tactic titles, and CTAs. Compact Japanese labels have controlled line limits and scale factors so no essential labels truncate.
- **Spacing and layout rhythm:** The live game uses court → large tactical popup → central result, with no persistent competition for attention. The library follows header → three-column brief → template carousel → coach/legend/CTA. The final compact-library rebalance keeps all major regions above the fold.
- **Colors and visual tokens:** Deep navy/black chrome, maple court, yellow selection/CTA, electric-blue opponent accents, red defensive emphasis, and green counter-play treatment reproduce the supplied hierarchy without reusing real team branding.
- **Image quality and asset fidelity:** The court, players, Kanny portrait, coach, defense diagrams, and five card routes use original generated raster assets. Their crops are sized for their final slots; no target illustration, logo, or character art is copied from the references.
- **Copy and content:** The tactical labels and Japanese explanations refer only to original Kanny Coach concepts. Real player names, team marks, and licensed logos are not used.
- **Home-screen hierarchy:** The comparison keeps the source's left hero/right action split, resource strip, dual missions, gold PLAY CTA, three learning cards, activity summary, and bottom navigation. The iPhone capture is wider than the 3:2 source canvas, so the action area uses the extra width without losing the above-the-fold sequence.

## Implementation checklist

- [x] Rebuild the main tactical surface in the dark arena direction.
- [x] Replace generic tactical art with original court, character, defense, and card imagery.
- [x] Rebuild the defense library around the supplied template-board composition.
- [x] Add a pre-game player-position check, an explicit game-start action, and a replayable generic tutorial entry in the game menu.
- [x] Make the reference-aligned home screen the default launch destination.
- [x] Connect PLAY, offense lab, defense lab, glossary, and settings from the home screen to their existing product paths.
- [x] Add a safe return-to-home entry in the in-game menu; it resets the live state before leaving so the large card popup never traps the player or leaves a clock running unseen.
- [x] Generate and validate original arena, squad, and shooting Kanny assets for the new home composition.
- [x] Verify Kanny-only, ball-handler-only, and both-player start states; normal play; defense-library layout; simulator installation; build; and tests.
- [x] Reduce the live game to the court situation plus a large tactical-choice popup, with automatic next-hand reveal and a large next-action prompt.
- [x] Add `AGENTS.md` guardrails preventing persistent auxiliary game chrome from returning.

## Final result

passed
