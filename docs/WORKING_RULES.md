# Harvest Afterdark | Godot 4.7.2, GDScript

Complete the requested task with minimal context and rework. Follow existing project rules. For questions, answer without editing. For implementation, proceed through verification without routine approval pauses. Ask only if a missing decision materially changes the result.

## Locate

- Reuse context already available. If available, check the current branch and relevant local changes once. Expected branch is `godot-phase1`. Protect unrelated edits.
- Start with the feature name, ID, error or function. Search filenames and symbols first. Read the matching function and necessary callers or data definitions. Expand only to answer a specific unresolved question. Consult relevant sections of file_map.md or architecture.md when needed. Verify against current code.
- Under `scripts/`, start with `world/<feature>.gd`. Use `world/world.gd` for input and interactions, `world/world_view.gd` for drawing, `ui/ui.gd` for windows and HUD, `autoload/game.gd` for state and day changes. Search these large files by symbol.
- Keep tool output small. Filter before returning results. Skip broad tree listings, generated files, asset dumps, full logs and repeated reads of unchanged code unless essential.

## Change

- Make the smallest complete patch. Reuse existing patterns. Avoid unrelated cleanup, rewrites and speculative features. Keep tuning in Balance, content in Data or module register(), saved state in Game.state. Preserve old saves and maps_dyn references.
- Edit source CSVs and run the relevant builder for items or gear. Never hand-edit generated databases. Use LimeZu first and the relevant art tool. In every report, name any asset that is not LimeZu: say which of Daniel's other packs it came from, and say clearly when no asset exists and the art was drawn in code. Avoid rebuilding all packs unless required. Respect terrain height and outdoor scaling.
- If a fix fails, inspect the first relevant error and test a specific cause. After two failed attempts at the same issue, reassess with new evidence before trying again. Report a concrete blocker if no useful check remains.

## Verify and report

- Inspect the scoped diff. Find the matching run_<name>() in tests/test_runner.gd and use `-- --only=<name>` during iteration. Add focused coverage when needed. Run the required full suite on the final code before declaring it ready. Capture logs locally when possible. Return failure excerpts and totals only.
- For visual changes, compare the affected view before and after under matching conditions. Provide the relevant comparison. Flag missing evidence or regressions. Never claim an unrun check passed.
- Follow existing delivery permissions. These instructions alone do not authorize a push. Keep the numbered report under 80 words unless more is needed. Give the outcome, changed paths, checks and remaining risks. Omit recaps, code dumps and routine narration.
- On request for HANDOFF, give only the goal, current state, changed paths or symbols, checks, failed approaches and next action in under 120 words. On resume, verify relevant changes and continue from that point.
