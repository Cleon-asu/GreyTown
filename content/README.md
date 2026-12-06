# Content

Story text you can edit without opening Godot.

- `cases/opening.json`: the title tagline, the calm walk, the shark alert and what people say before it.
- `cases/phase1.json` to `phase4.json`: one case each. `lead` (the line at the top), `alert` (the notification when the case starts), `intro_line`, `barks` (one list of lines per person, by node name `Npc1` to `Npc5`), `scraps` (the clues and their phone pages), `post` (the reply to post: one choice has `"right": true`, the others a `why`), `verdict`, `skill`, `habit`.
  - `decide` (case 1: Like or Report under the fake post): `post`, `prompt`, `like_why`, `report_done`, and `report`, the "Why are you reporting?" panel that opens on Report: `account`, `title`, `sent`, `facts` (the account file shown above the options, plain lines from the clues) and `options` (`text`; the right one has `"right": true`, the others a `why` line shown when picked). The options show in a different order each time; only the right one sends the report. Without `report`, Report goes through at once.
- `photos/`: real pictures for the phone. A clue with `"photo": "shark_fake"` or `"art": "marina_real"` shows `photos/shark_fake.png` or `photos/marina_real.png` when that file exists; until then the game draws a placeholder.
- `multiplayer/vex_decoys.json`: Minister Vex's fake clues (multiplayer, hidden for now).

Clue ids must match the `HiddenSpot` nodes in `world/` (`scrap_id`). Change an id in both places.
