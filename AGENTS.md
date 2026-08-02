# Kanny Coach UI Guardrails

## Change-control protocol

- Before editing implementation, declare the exact behavior to change, the files/layers expected to change, and the behavior that must remain unchanged. Do not make an undeclared follow-on change because an implementation outcome differs from an assumption.
- Treat `docs/change-control.md` as the product-behavior contract and update it in the same change set whenever user-visible behavior, game rules, scenario data, or a rendering source of truth changes.
- Keep the specification, implementation, and regression tests synchronized. A behavior change is incomplete until all three identify the same before/after contract.
- Every handoff must state: declared change, intentionally unchanged behavior, specification diff, code diff, and verification evidence. If a requested change would alter another protected behavior, stop and obtain a new explicit declaration instead of expanding scope.
- A refactor or test-only change must still declare that product behavior is unchanged and prove it with the applicable regression tests.

## Protected game-state contract

- Stage-start selection, card evaluation, situation transitions, defensive-pattern selection, offensive formation, Kanny position, and ball-handler position are game-state inputs. A presentation or review change must never rewrite, regenerate, substitute, or normalize them.
- A review replay begins from the `ReviewRecord.snapshot` captured when the player selected a card. The review board may render that snapshot differently, but must not request a new stage start or replace its formation, defender pattern, Kanny position, or ball handler.
- A review replay may show the recorded card movement and the card result's authored transition. It must not change the live game's random-selection policy or game-state data in order to make the replay easier to render.
- Keep random-selection rules in the gameplay specification; do not add no-repeat, fixed-first-state, or fallback-selection behavior unless it is explicitly declared as a game-rule change.
- Size a review tactical court before adding review controls. Preserve the half-court scale and use the largest available area; compact controls may overlay it but must never compress it into a strip. During playback, do not add persistent banners, tab rows, captions, or footer buttons around the board.

## In-game focus

- The live game screen must show the current court situation as its primary content.
- Do not add persistent scoreboards, side rails, action history, replay buttons, character panels, or a card deck around the court.
- During every situation read, render all five offensive and five defensive players at normal opacity with readable on-court identity labels. Keep Kanny and the ball handler explicitly named; use short role IDs for the other players so the court stays readable.
- Keep explanatory prose behind an explicit, small "ヒント" control. The default situation view must not place a narrative card or heavy gradient over the court.

## Tactical selection

- Every playable loop must follow this immutable order: pre-game highlights → game situation and defense pattern → tactical options → decision result → next game situation and defense pattern → next tactical options.
- Keep every situation-and-defense screen open until the player explicitly confirms that they have reviewed the full court. Never use a timer, cover dismissal, or another background event to open tactical cards.
- Keep every non-terminal decision result on screen until the player explicitly selects "次のシチュエーションを確認".
- Present tactical cards in one large modal/popup above the court, not in a persistent bottom rail.

## Outcome feedback

- Treat card-choice quality and the resulting court situation as separate signals.
- Display feedback in a large central treatment; use green for positive, yellow for caution, and red for negative.
- A non-terminal result must name a concrete next defensive pattern; a generic success/failure state alone is insufficient.

## Defensive court diagrams

- `courtDiagrams` is the only placement source for a defensive pattern. Do not derive a defender coordinate from tags, assignment names, or rendering offsets.
- Author one explicit top-down diagram for every compatible `(defensive pattern, offensive formation)` pair. Each placement must name both its defender assignment and the offensive role it covers.
- Treat the calibrated `CourtLayout` floor polygon as a hard boundary. The basket, backboard, sideline, and arena surround are never valid player positions.
- Keep exactly one explicit `isPrimaryCoverage` marker per non-conceded offensive role. A double-team helper is supplementary, never primary; every intentionally open role must be declared in `concededRoles`.
- Preserve front/back readability through `CourtLayout.depth`; never override depth using insertion order.
- The Defense Lab thumbnail must be built from the same authored diagram as the playable court, not a fixed placeholder image.

## Required verification

- Before handing off a defense-data change, run `DefensiveFormationSelfCheckTests`, the diagram-to-renderer presentation test, full content validation, and the situation-transition coverage test.
- The transition coverage must prove every card in a non-terminal choice set reaches a distinct next defensive court when the design intends different tactical consequences.
- A floor-boundary, basket-overlap, defender-overlap, missing-mark, undeclared-concession, label-layout, or renderer-projection failure blocks handoff.
