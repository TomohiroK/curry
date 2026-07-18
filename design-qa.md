# Kanny Coach Visual Redesign QA

## Comparison target

- Source visual truth: `/Users/tomohirok/Downloads/ChatGPT Image Jul 18, 2026, 12_53_55 PM.png`
- Rendered implementation: `/private/tmp/kannycoach-visual-redesign-v4-ffmpeg-preview.png`
- Full-view comparison evidence: `/private/tmp/kannycoach-visual-comparison-v4.png`
- Viewport: iPhone 17 Pro simulator, landscape, rendered capture 1400 × 644 after orientation normalization.
- State: first tactical situation, before the player opens the selectable hand. The reference's upper-right tactical board is the direct comparison region; its left hero and lower character-sheet regions are presentation-board material rather than an in-game state.
- Focused-region comparison: not separately needed. The HUD, court/player art, defense template, and five-card rail are all legible in the full-view comparison.

## Comparison history

1. **Initial redesign capture** — `/private/tmp/kannycoach-visual-redesign-v2-landscape.png`
   - [P2] The first-play screen left the hand area visually sparse while the source makes tactical cards a primary surface.
   - Fix: render five inactive card slots in the preview state while preserving the existing explicit `カードを開く` interaction.
2. **Card-preview capture** — `/private/tmp/kannycoach-visual-redesign-v3-preview.png`
   - [P2] The generated tactical route illustration was scaled as a full tall card, making the route nearly invisible in the small in-app card slot.
   - Fix: crop the generated card illustration to fill its measured route-art slot.
3. **Final capture** — `/private/tmp/kannycoach-visual-redesign-v4-ffmpeg-preview.png`
   - Recompared with the source in `/private/tmp/kannycoach-visual-comparison-v4.png`.
   - No actionable P0/P1/P2 differences remain for the active gameplay surface.

## Findings

- [P3] The source concept sheet shows a large standalone hero illustration and a character-expression catalog outside the tactical board. The implemented app instead keeps the original Kanny character visible on the court, identity plate, and hand panel so the playable landscape screen retains enough space for the tactical interaction.
  - Location: source left/lower presentation-board regions versus in-game screen.
  - Evidence: both are visible in the final side-by-side comparison.
  - Impact: this is a deliberate scope difference, not a gameplay usability issue.
  - Follow-up: add an optional pre-play character showcase only if a separate landing/onboarding screen is requested.

## Fidelity surfaces

- **Fonts and typography:** Heavy rounded hierarchy is used for the Japanese mission, timer, defensive label, and card titles; small labels are restrained to preserve legibility at landscape phone scale.
- **Spacing and layout rhythm:** The screen follows the source's dark mission band, central court plus defense readout, and bottom five-card rail. Rounded navy surfaces, compact gaps, and card widths were verified on the target simulator.
- **Colors and visual tokens:** Deep navy panels, warm ivory background, maple court, gold call-to-action, teal/coral/indigo card accents, and high-contrast white copy reproduce the source's information hierarchy without reusing its team identity.
- **Image quality and asset fidelity:** Court, three player roles, tactical-card diagram, and defense template are generated raster assets. Player sprites use verified RGBA edges; no code-drawn player or court asset remains.
- **Copy and content:** All gameplay copy refers to the original Kanny character. No real athlete names, team marks, jersey numbers, or protected branding are present.

## Implementation checklist

- [x] Replace geometric court/player art with original generated assets.
- [x] Rebuild HUD, defense template, and hand rail around the reference composition.
- [x] Keep preview cards inactive until the existing open-hand action is chosen.
- [x] Verify app build, tests, and the final simulator render.

## Final result

passed
