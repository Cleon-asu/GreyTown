# Content

Story text you can edit without opening Godot.

- `cases/opening.json`: the title tagline, the calm walk, the shark alert and what people say before it.
- `cases/phase1.json` to `phase4.json`: one case each. `lead` (the line at the top), `alert` (the notification when the case starts), `intro_line`, `barks` (one list of lines per person, by node name `Npc1` to `Npc5`), `scraps` (the clues and their phone pages), `post` (the reply to post: one choice has `"right": true`, the others a `why`) (only used by a case that has no `decide`, `compare` or `sort`: today that is case 4. Cases 1 to 3 end on their own mechanic and the phone hides "Post the truth" for them, so their `post` blocks are unused data; `ui/tools/capture_screens.gd` still reads them), `verdict`, `skill`, `habit`.
  - `decide` (case 1: Like or Report under the fake post): `post`, `prompt`, `like_why`, `report_done`, and `report`, the "Why are you reporting?" box that a line draws out of the Report button: `title`, `sent` and `options` (`text`; the right one has `"right": true`, the others a `why` line shown when picked). The options show in a different order each time; only the right one sends the report. Without `report`, Report goes through at once.
- `photos/`: real pictures for the phone. A clue with `"photo": "shark_fake"` or `"art": "marina_real"` shows `photos/shark_fake.png` or `photos/marina_real.png` when that file exists; until then the game draws a placeholder.
- `video/ending.ogv`: the ending video. It plays full screen when the player goes through the Daily Tide door in the finale; Esc or a click skips it after 3 seconds. Godot only plays Ogg Theora, so to replace it re-encode the new video to Theora video + Vorbis audio with the same name (for example `ffmpeg -i new.mp4 -c:v libtheora -q:v 6 -c:a libvorbis -q:a 5 ending.ogv`, which needs an ffmpeg built with libtheora, such as Homebrew's `ffmpeg-full`).
- `multiplayer/vex_decoys.json`: Minister Vex's fake clues (multiplayer, hidden for now).

Clue ids must match the `HiddenSpot` nodes in `world/` (`scrap_id`). Change an id in both places.
