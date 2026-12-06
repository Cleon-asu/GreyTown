# Content

Story text you can edit without opening Godot.

- `cases/opening.json`: the title tagline, the calm walk, the shark alert and what people say before it.
- `cases/phase1.json` to `phase4.json`: one case each. `lead` (the line at the top), `alert` (the notification when the case starts), `intro_line`, `barks` (one list of lines per person, by node name `Npc1` to `Npc5`), `scraps` (the clues and their phone pages), `post` (the reply to post: one choice has `"right": true`, the others a `why`) (only used by a case that has no `decide`, `compare` or `sort`: today that is case 4. Cases 1 to 3 end on their own mechanic and the phone hides "Post the truth" for them, so their `post` blocks are unused data; `ui/tools/capture_screens.gd` still reads them), `verdict`, `skill`, `habit`.
- `photos/`: real pictures for the phone. A clue with `"photo": "shark_fake"` or `"art": "marina_real"` shows `photos/shark_fake.png` or `photos/marina_real.png` when that file exists; until then the game draws a placeholder.
- `multiplayer/vex_decoys.json`: Minister Vex's fake clues (multiplayer, hidden for now).

Clue ids must match the `HiddenSpot` nodes in `world/` (`scrap_id`). Change an id in both places.
