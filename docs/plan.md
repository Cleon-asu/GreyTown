# Grey Town: game plan and status

**Last updated:** 2026-12-05 (team folders: the project split by who works on it)
**Engine:** Godot 4.7.2, GDScript, GL Compatibility renderer
**Target:** web build on itch.io, played in a desktop browser
**Multiplayer:** 1v1 mode (The Spy vs. Minister Vex), tracked in [multiplayer_plan.md](multiplayer_plan.md). Hidden for now: its button is off the title until it is adapted to the new story.
**Source:** storyboard `cascais-spy-storyboard-A3.html` (Version A, v3), adapted here to one isometric 3D island

Status legend: `todo` · `in progress` · `done` · `blocked (why)`

---

## 1. Status at a glance

| # | Milestone | Status |
|---|---|---|
| M0 | Project setup: Godot MCP, folders, main scene, web export preset | in progress (web export templates still missing) |
| M1 | Island: grey-box 3D layout, iso camera, click to walk with pathfinding, camera follow | **done** |
| M2 | Buildings: door click, zoom plus cutaway transition, dollhouse interior, exit | **done** |
| M3 | Magnifier: hold to reveal hidden spots, click to collect scraps, HUD counter | **done** |
| M4 | Evidence board: click two scraps to link, lock or bounce back with a reason | **done** (now multiplayer only; solo uses the phone, S1) |
| M5 | Tip card, color returns on the island, next lead marker | **done** |
| M6 | Phase 1 complete end to end, with the opening | **done** |
| M7 | Phases 2, 3 and 4: interiors, scraps and case data | **done** |
| M8 | News finale | **done** |
| M9 | Web export uploaded to itch.io and tested in a browser | blocked (web export templates not installed) |
| M10 | Polish and playtest: decoys, reasons, sound | todo |
| ART | Swap the grey-box buildings for the real 3D models | blocked (models not delivered yet) |
| MP | Multiplayer 1v1 (see [multiplayer_plan.md](multiplayer_plan.md)) | hidden (MP0 to MP5 done; needs adapting to the new cases and the phone) |
| S1 | New story: playable opening at the marina, shark alert, the spy's phone, four new cases, House No. 7 and the computer centre | **done** |
| T1 | Team folders: mechanics, ui, world, models, art, content, audio, docs; a team guide (`README.md`) and a note per folder | **done** |

---

## 2. Decisions

| Date | Decision |
|---|---|
| 2026-12-05 | The game is called **Grey Town**, not Cascais Spy. |
| 2026-12-05 | The whole game takes place on one isometric island. Every mission happens there. |
| 2026-12-05 | The spy walks the island: click to walk, pathfinding around buildings, the camera follows. |
| 2026-12-05 | Entering a building: the camera zooms to the door, the roof and front walls fade out, and a dollhouse interior at the same angle is swapped in mid-zoom. The interior is its own larger room. The spy can walk around inside. |
| 2026-12-05 | **The island is 3D**, not layered PNGs. Fixed isometric orthographic camera. 3D models come later; until then everything is basic geometry (grey box). This replaces the earlier layered-PNG decision. |
| 2026-12-05 | Scope: the full game on the storyboard's 2-day plan (opening, four phases, board, tip cards, grey to color, news finale). |
| 2026-12-05 | **The magnifier is a first-person close-up.** Holding it swoops the camera from the isometric view into the spy's eyes (a dolly zoom from orthographic to perspective) and back out on release. The clue under the pointer stays under the lens. Look around by pointing at a screen edge or with A/D/W/S and the arrows; the wheel zooms. Clues show only within 25 m and in sight (not behind a building). The spy can still click to walk. Opening the board or using a door cuts straight back. |
| 2026-12-05 | **New story (shark scare, fake account, AI photo, bots, the receipt) on the same island.** No separate line scenes or map screen: the "map pin" is the glowing lead marker over the next building, and the rooms stay dollhouse interiors. |
| 2026-12-05 | **The spy's phone replaces the evidence board.** Clues (the dropped phone, the wall poster, the account page, the photos, the receipt) open on the phone, and each case ends by posting the right correction from 2 or 3 choices. A wrong pick explains why; no penalty, no fail state. |
| 2026-12-05 | **Desktop browsers only.** Mouse and keyboard; "tap" in the pitch is just wording. |
| 2026-12-05 | **Multiplayer is hidden while the story changes.** The Multiplayer button goes away; the code stays to adapt later. |
| 2026-12-05 | **The opening is playable.** No cutscene, no skip: after Start the spy walks the marina on a calm evening, in full color, with no lead and no magnifier. After 16 s, or 10 m of walking, the shark alert fires on every phone, the crowd panics, the colors drain, and a passer-by drops a phone next to the spy. The magnifier comes with the first case. |
| 2026-12-05 | **Phase 1 is a text alert** from the lookalike `@CascaisTownHal1`. Phase 2 is the same scare with AI "photo proof" (a shark with fingers). The fake account's location leads to House No. 7. |
| 2026-12-05 | **The buildings change roles.** The Town Hall stays closed, with a notice by its door. The café is House No. 7 (case 2). The laundromat is the computer centre (cases 3 and 4). The old hotel is closed for the season. The finale stays at The Daily Tide. |
| 2026-12-05 | **Case locations moved into plain sight.** The computer centre (case 3) was the middle house of a row, hidden behind other buildings. Case 3 now goes to the red-roofed house at the far left corner (`B6_ComputerCentre`); case 4 goes to the Town Hall (it opens from case 4, with its clues inside: receipt, email, flyer; its notice and closed line stay for cases 1 to 3); The Daily Tide (the finale) is the big blue bell tower (`B5_BellTower`, id `newspaper`). The old hidden house is now a plain house (`B3_HouseC`). A building only gets the lead flower on its door once it is unlocked (`Island.show_lead`), and a locked building can say its own line (`Building.locked_line`). |
| 2026-12-05 | **Rooms are clean on the island.** A room stands on the island, 0.06 m above the paving tiles (`INTERIOR_LIFT`), and the tiles, bushes, planters and lamps inside its footprint are hidden while the spy is in it (`Island.hide_street_in`, restored by `show_street`). After case 4 the lead flower marks the bell tower door (the finale has no room, so `Island.show_lead` treats it as a usable door). |
| 2026-12-05 | **Hedges close the hidden lanes.** The lanes behind and between the buildings were hidden from the camera and the spy could walk in and get lost. Seven hedges of round bushes (`Hedge`, `NavRegion/Hedges`) cut their mouths out of the navmesh, so neither click nor WASD enters them: the lane between the houses and the café annex (H2a, H2b), the island sides (H3 west, H5 east), the lane between the Town Hall and the Chapel (H4), and the back of the Hotel/Town Hall alley and the west end of the corridor behind the houses (H7, H6), which seals the whole back strip. The alley and that corridor stay open as a dead end so the spy can reach the Hotel door (still closed, "The old hotel is closed for the season"; no room yet). The Chapel and House B doors are out of reach (never enterable). |
| 2026-12-05 | **The crowd lives and the people take the town's colours.** Rigged characters join the colour groups by the hue of each material (red group = pink, red, orange, brown; yellow; green; blue = blue and purple; skin, shirts and dark colours neutral), so they grey with the town and regain colour with each wave. Npc1 to Npc5 and the other walkers stroll to random spots on the navmesh instead of looping. A `CrowdDirector` brings extra people out from behind buildings (only while hidden from the camera: behind a building or off screen), they walk or run (by story mode) to the forest on the west edge or board one of three boats off the beach, and are removed once out of sight, so nothing runs for people who are gone. Spawns pause while the spy is in a room. Materials are shared between characters, so people coming and going do not grow `ColorFX`. |
| 2026-12-06 | **The panic never stops, it only fades; after case 4 the town protests.** From the shark alert on, extra people always run for the forest or a boat; each solved case lowers their speed and number (case 1: full run, 8 at once; case 4: a slow run, 4 at once; table `PANIC_BY_CASE` in `crowd_director.gd`). The calm and "phones" crowd moments are gone from cases 1 to 4 (the opening stays calm until the alert; the 4 s alert card still makes the named characters stare). When case 4 is solved every character that can walk gathers in an arc in front of the Daily Tide tower, jogging, then protests: faces the tower, hops to a chant, holds a placard; extra people keep joining. A lane in front of the door stays clear. The player walks to the door as before: it opens the front page, and the **ending video** will play there (`_play_ending_video` in `main.gd` is an empty hook until the video is delivered). Kids, grandparents, the two coats and the reader have no walk animation, so they stay put as onlookers. |
| 2026-12-06 | **Running people throw their arms up.** While a person runs in panic their arms go overhead and flap out of step; at the protest they pump up with the chant (`ArmFlail`, a skeleton modifier, so no new animation clips). It works on tophat, baker, waiter and worker. The lady, the boss and the dress character cannot do it yet: the lady and boss have no arm bones and the dress's arms are weighted to the hips, so they run with arms down until the Blender rigs are re-exported with arms skinned to `arm.L/R` (`models/characters/README.md`). |
| 2026-12-06 | **Everyone runs for the boats.** The forest exits are gone: extra people step out from behind a building and run (walk, in the calm opening) to a free boat off the beach, board it and sail away. In panic the named walkers (Npc1, 2, 3, 5, 13, 14) do the same instead of strolling at random, but they only leave for 20 to 40 s: they come back from behind a building and run for the boats again, so their lines are never gone for good. The informant (Npc4, filming) and the still-pose people stay put. Boats leave 2 s after the last passenger and a new one sails in 3 to 6 s later. In the finale people who are away return and join the protest; in a multiplayer match the named walkers do not sail. |
| 2026-12-06 | **Case 4 witnesses are never stuck on a boat.** When the story stops sending the named walkers to the boats (case 4, the finale, a restart), the ones already aboard (also on boats already sailing) come back at once, and the ones still walking to a boat turn round and free their seat; in case 4 a rider that sails is back after a moment instead of 20 to 40 s. Checked: with all six named walkers aboard in case 3, all six are in town 0.5 s after case 4 starts. |
| 2026-12-06 | **Small UI changes.** (1) The opening bar says only "A calm evening at the marina." (2) The first time the feed shows the post in case 1 and in case 2, the posts under it fade out more and more (full opacity from then on; `GameState.focus_seen`). (3) Icons that the player must use hop and settle (`Hud.nudge`): the magnifier, the inventory bag and, once the bag is open, the Phone slot. `ToolHints` makes them hop as soon as the tool is needed (a post waiting on the phone in cases 2 to 4, the reply in case 4, clues left to find with the magnifier) and again every 10 s until the player uses it. (4) The case 2 photo no longer glows a red circle around the fin under the lens; the player finds it alone, and the teal tick still confirms a found detail. The icon hop is big on purpose (peaks of 56, 34, 20, 10 and 4 px, no swell and no ring; constants at the top of the nudge block in `hud.gd`). In case 2 the photo only says that something looks suspicious (the fin and the sign); what is wrong with it (the fingers, the scrambled sign) is only said after the side-by-side. |
| 2026-12-06 | **UI texts never overlap.** The narration caption (Story) sits above the HUD message line and both grow upward when a text wraps, so a caption and a message can show together without covering each other; the message line is also cleared when a caption starts, so the last case's lead line no longer lingers under "Case N: ..." (found in the case 3 walkthrough shot). A scripted sweep of every visible text and panel (title, opening, alert, each case's phone pages, report panel, photo compare, bot sort, tip cards, survey, a room with the bag open, long texts) found no other overlap. |
| 2026-12-06 | **More time to read, blurred wall paper, bigger flowers.** Story text stays up longer (opening alert 9 s, later case alerts 8 s, case intro lines 10 s, first hint 12 s; constants at the top of `main.gd`). The first hint reads "A calm evening at the marina. Use WASD to take a walk" (touch devices see "Drag at the bottom left..."). The paper on the Town Hall wall is blurred (`blur_paper.gdshader`) so it cannot be read from outside, also not in the magnifier close-up; it comes into focus when the `notice` clue (the big version) is found. The yellow clue flowers are 2 px bigger (outer radius 23.5 -> 25.5). |
| 2026-12-06 | **Magnifier hint every case; Like / Report cannot be skipped.** Every case start tells the player to use the magnifier to find the clues ("Use your magnifier to find the clues. Hold Space or the right mouse button.", `case_hint` in `opening.json`, once per case; case 1 keeps its longer "you're the spy" line, case 2 shows it when its sticky intro line goes, case 4 after the survey). While a case waits for Like / Report (`Phone.decide_ready`), the phone's X is hidden and Esc / P / B / I do not close it: the player has to Report (Like only explains, then Report is still needed). |
| 2026-12-06 | **Hints with hops, room hints, and case 2/3/4 changes.** The first hint reads "...Press WASD to take a walk". Every magnifier text also makes the magnifier icon hop (`ToolHints.want_magnifier()`: now and every 10 s until the magnifier is held): case 1's intro line, case 2 when its sticky line goes, case 4 after the survey, and in every case room 6 s after the welcome line ("Use your magnifier to look around the room...", only while clues are left there; not in the hotel). Case 3 starts with "Go to the computer centre..." (a case can carry its own `case_hint`) and has no bag/phone hop (`phone_hint: false`). Case 2's photo draws no circles at all (red hint ring and teal found ring gone, in the phone and the side-by-side). Case 3's bot test has 6 accounts (3 bots, 2 humans, the Ministry last). In case 4 Npc1 to Npc5 stand still at home (`CrowdDirector._holds_story_walkers`); people returning from the boats now only come back from a place that connects to home, and the ones on the beach side go back up the stairs. |
| 2026-12-06 | **The case 4 people stand in the open.** Npc3 and Npc5 stood behind buildings at every zoom (checked with `Island.is_behind_building` and a stricter 7-ray test toward the camera), so they could not be seen or clicked. Npc3 moved from (2, 1.5) to (3, 1) and Npc5 from (-13.5, 1.3) to (-10, 14), both on open walkable ground connected to the spy, with no building within 2.2 m. All five now pass the test at the play zoom and the close-up zoom. |
| 2026-12-06 | **Cases 3 and 4 follow mineakb's content.** Case 3 is in the computer centre (`computer_centre`). Case 4 is "The 87% claim" in the old hotel (enterable from case 4, the Hotel alley from #17 leads to its door): the paper puzzle plus asking the five townspeople. This replaces the earlier "case 4 in the Town Hall" move: the Town Hall is closed again (notice only) and its three case-4 spots were removed. In case 4 the named walkers do not sail to the boats, because the spy has to ask them (`CrowdDirector.ASK_PHASE`). |
| 2026-12-06 | **The beach is closed to the spy; the informant stands on the island.** The new stairs and low beach were not reliably walkable (the spy could only slip down by a ledge, and could not reach the informant at the water's edge). The informant (Npc4, "man by the marina") now stands at the east edge of the paved area, next to the stairs, so the case 2 clue is reachable. A red rope on low posts (`Barrier`, `mechanics/world/barrier.gd`, a `Hedge` that cuts its strip out of the navmesh) runs along the top of the stairs and across their head, so neither a click nor WASD goes down. Crowd people are not blocked: they reach the boats over the navmesh to the top of the stairs, then down the `CrowdDirector/Stairs` marker line, then across the sand and the plank. |
| 2026-12-06 | **Reporting needs the right reason.** In case 1, tapping Report on the fake post draws a thin line out of the Report button, across the phone's edge, up into an open box (no fill, no bottom edge) as in the team's sketch: "Why are you reporting this account?" and a numbered list of three reasons: it pretends to be the Town Hall (right), it sends too many ads, it is rude to people. A wrong reason only shows a one-line hint and the player picks again; the right one sends the report (the grey lifts, the case closes as before). Esc, a click outside or tapping Report again closes it without reporting. Content-driven (`decide.report` in `phase1.json`, drawn by `ui/report/report_panel.gd`), so another case can reuse it. |
| 2026-12-06 | **The ending is a video.** In the finale, going through the Daily Tide door plays `content/video/ending.ogv` (the team's cutscene, 47 s, 1280x720, Ogg Theora + Vorbis, 17 MB) full screen (`ui/story/ending_video.gd`); the town's music stops meanwhile. Esc, Space, Enter or a click skips it after 3 seconds (a "Skip (Esc)" hint fades in then). The front page and the colour-return scene are gone from this flow: all four colours are already back after case 4. After the video the camera pulls back and the final card (four habits, Play again) shows. Godot only plays Theora, so the team's MP4 was converted with ffmpeg and libtheora (`ffmpeg -i cutscene.mp4 -c:v libtheora -q:v 6 -c:a libvorbis -q:a 5 ending.ogv`); to replace the video, re-encode the same way (see `content/README.md`). The front-page code stays in `story.gd`, unused. |
| 2026-12-05 | The title stays **Grey Town**; the story text calls the town Cascais. Skills, habits, NPC lines and tip cards are short and in English, in the case files. Photos are drawn in game until real images go in `res://content/photos/<art>.png`. |
| 2026-12-05 | Mission placement as in section 4 (question 1). |
| 2026-12-05 | The player is the storyboard spy: teal coat, coral scarf, dark hat (question 2). |
| 2026-12-05 | The target art style is the render (third reference image): white walls, terracotta and blue roofs, a forested hill, a sandy beach (question 3). |
| 2026-12-05 | Rigged characters from Blender replace the grey-box people: the player is the detective (`models/characters/detective.glb`), the crowd uses `lady.glb` and `bomber.glb`. Legs animate (idle, walk, run); arms never move. Each has one still 3D eye (a white half-disc with a half-disc pupil) built in Godot and tunable in the Inspector, so it takes light and the hat brim's shadow. Spy speed 4.5 → 3.4 to suit the run cycle. The camera looks down at 27.8° instead of true isometric (35.264°) so faces show. A boss model exists (`boss.glb`) but is not in the game yet. See `models/characters/README.md`. |
| 2026-12-05 | **Night look.** The town is lit as a night scene (moonlight, fog, glow), with the same shapes and color mapping as before: cool blue-grey when grey, deeper colors when restored. Interiors stay bright. Details are in `art/README.md`. |
| 2026-12-05 | **Cinematic follow camera.** Still a fixed isometric orthographic camera, but closer (play zoom 12, wider on touch screens and narrow windows), with a zoom that breathes (out while walking, slowly in when standing still), look-ahead with a small dead zone, a framed point kept on walkable ground, and a slightly lower tilt when pushed in. The player keeps the wheel zoom. Tunables are exports on `CameraRig` (`mechanics/camera/camera_rig.gd`). |
| 2026-12-05 | **Colour waves.** Colour no longer changes everywhere at once. In solo play a returning colour spreads over every surface as a wave from the building where its case was solved (about 4 s); the finale brings all four back from the town centre (about 5 s); at the alert the colour drains as a reverse wave that closes in on the Town Hall, the source of the fake post (about 4 s). The Report lift and the multiplayer paths stay an instant uniform fade. Before every wave the camera smoothly pulls out to the wide shot over the whole town (`Main._camera_wide`, skipped if it is already there) and the wave starts only once it arrives; after the alert drain it returns to the spy. `ColorFX` (`reveal`, `reveal_all`, `drain`, `restore_at`) drives it and the shared `greyable.gdshaderinc` does the per-pixel maths, so buildings, floors, props and people all change as the wave reaches them. |
| 2026-12-05 | **Title magnifying glass.** The title screen has a big magnifying glass behind the letters (centred on the name, the handle toward the bottom-right corner); the town is grey inside it and keeps its night colours outside. It is the in-game lens: the ring and handle live in `art/shaders/magnifier_lens.gdshaderinc`, shared by `magnifier_lens.gdshader` and the new `title_lens.gdshader`. Position and size are constants at the top of `ui/story/story.gd`. |
| 2026-12-05 | **Title intro: the lens finds its focus.** Before the title shows, the magnifying glass fades in with the town inside it out of focus (blurred, slightly enlarged); the handle rocks a few degrees each way while the blur hunts for the focus (nearly sharp, slips, settles), then it is sharp and the name writes itself, followed by the tagline and Start. About 2.9 s of focusing; plays every time the title appears; a click or any key skips straight to the finished title (and does not start the game); the Start button cannot be pressed until it is visible. The blur is the screen texture read from a smaller mip in `title_lens.gdshader` (`blur`, `zoom`); the timing and rocking are constants at the top of `ui/story/story.gd` (`INTRO_*`). |
| 2026-12-05 | **Painted forest along the island's back edges.** The old dark `Hill` (17 teal clumps) is replaced by a `Forest`: two layered ridges (front and mid) of about 20 big canopy lumps that hug the island's two back edges and taper off at the side corners, plus light canopy dabs along the treeline (about 30 meshes in all). It rises straight out of the sea and leaves open water beyond the island's sides (a first, wider version that filled the whole background was cut back as too broad). It uses its own painted shader, `watercolor_forest.gdshader` (wobbly edges, brush-stroke and mottled tone, lighter on top, paper grain), has no instance uniforms and casts no shadows. It stays in the green colour group: grey while the town is grey and green when the green colour (or its wave) arrives. The lumps are real nodes in `world/island.tscn`, so they can be moved or deleted in the editor. |
| 2026-12-05 | **Forest as cloud clumps.** The forest's lumps no longer show as separate overlapping spheres. They are grouped into five clumps (`FrontLeft`, `FrontCorner`, `FrontBack` in front, `MidLeft`, `MidBack` behind), and each clump is one smooth mass, like a cumulus cloud: its puffs stay distinct round bulges, joined by only a thin rounded crease so it is one mass (`ForestClump`, a smooth union of the puffs over `blend` = 0.5 m; bigger values melt it into a metaball look, which was rejected). The small light canopy dabs became round puffs on top of the clump under them. The puffs are still nodes in `world/island.tscn` (hidden children of each clump); after moving one, press **Rebuild** on the clump to bake its mesh to `world/forest/`. The bake merges triangles wherever the surface moves less than `max_error` (0.15 m, under the shader wobble), so the five clumps are about 11,500 triangles and 200 KB in all. |
| 2026-12-05 | **The colourful town is clean.** All the dirty, noisy painting belongs to the grey town and fades out where the colour comes back (with the colour waves): the buildings' dirt washes, grime strokes and stroke tone (`restored_dirt`, now 0 instead of 0.7), the forest's brush strokes and mottling (`restored_noise` = 0), and the wandering toon light/shadow edge (`toon_edge_noise`), which looked like dirt on grazing roofs. The paper grain and the outline wobble stay in both states. |
| 2026-12-06 | **Flat two-tone forest.** The forest no longer paints its own light gradient (lighter tops and higher parts). Its base is one flat colour (albedo × `flat_gain` 1.6) that the toon light splits into two tones, a lit side toward the sun and a shadow side, like a cel-shaded cloud and like the buildings' faces. This is the look in both states; while grey, the brush strokes and mottling still go on top. |
| 2026-12-05 | Color mapping as in section 4. The models are painted in full color and the game greys them (question 4). |
| 2026-12-05 | The magnifier also works outdoors (question 5). |
| 2026-12-05 | NPCs: a looping crowd plus a few one-line remarks, no dialogue trees (question 6). |
| 2026-12-05 | Buildings with no mission are decorative, with a locked door and a one-line message (question 7). |
| 2026-12-05 | ~~The title shows the town in full color. The opening drains it to grey (siren, fake alert, panic), then "You are the spy". Skippable.~~ Replaced by the playable opening below. |
| 2026-12-05 | Entering a building also fades out the buildings standing between it and the camera (the bell tower hid the Town Hall). The Town Hall door moved 2 m left so it shows from the street. |
| 2026-12-05 | The magnifier is held with Space or the right mouse button, or switched on and off with the HUD button. Clues show only inside the lens. Clicking a clue walks the spy to it and collects it. |
| 2026-12-05 | Clicking anywhere on a building the spy may enter takes the spy to its door and inside. Clicking near its door does the same. |
| 2026-12-05 | After a case: tip card, the spy steps out, the camera pulls back, the color fades in over the island, then the camera shows the next lead. |
| 2026-12-05 | **Folders by team** (section 7): `mechanics/` code, `ui/` screens and the designer's mockups, `world/` the island and rooms, `models/` the .glb files, `art/` materials, shaders and textures, `content/` case text and phone photos, `audio/`, `docs/`. The team guide is the root `README.md`. |
| 2026-12-05 | **The UI stays built in code.** The designer draws PNG mockups (`ui/mockups/`, 1920×1080); a programmer builds them in the screen's folder. |
| 2026-12-05 | **Assets go back and forth through one HTML file**, `ui/mockups/asset_exchange.html`: a screenshot of every screen with a drop box; the designer downloads a .zip to unzip into `ui/mockups/`. No server, no accounts. |
| 2026-12-05 | **The phone says where the missing clues are.** Pages that still lead to a clue (a post's account, a notice's link, a photo's odd detail) are marked NEW LEAD in the case file, and their buttons are coral until followed. |
| 2026-12-05 | **Addons in the repo:** `tube` and `webrtc_native` (Windows, Linux and macOS libraries only; the web build uses the browser's WebRTC). `godot_ai` stays out of the repo (question 13): teammates see a harmless missing-plugin and missing-autoload error, and must not commit the removal of its lines from `project.godot` (README, Getting started). |

**Assumed until you say otherwise:**

- The storyboard's separate city map with pins is dropped. The next lead is a glowing marker over a building on the island, with one line of lead text.
- The storyboard's walkable side-view scenes are replaced by the island plus the dollhouse interiors.
- Case data stays in JSON as in the storyboard, but hidden spots are placed by hand in the Godot editor and referenced by id.
- Questions 8 to 12 use their defaults (section 10).

---

## 3. Godot setup

- **godot-ai MCP: active.** Server and plugin 4.4.2, connected to the editor session `great-town` (Godot 4.7.2-stable, official build).
- **Project settings (done):** main scene `res://mechanics/main.tscn`, autoload `ColorFX`, base resolution 1920×1080 (a 1280×720 window when run from the editor), 2× MSAA, GL Compatibility renderer (the right one for web).
- **Missing: web export templates.** None are installed for 4.7.2. In the editor: Editor > Manage Export Templates > Download and Install. Then add a Web export preset (Project > Export).
- **Addons:** `tube` and `webrtc_native` are committed, so a clone runs multiplayer. **`godot_ai` stays out of the repo (decided)**, but `project.godot` enables it and its `_mcp_game_helper` autoload, and the plugin writes that autoload back every time the editor starts with it. A teammate who clones the repo gets a missing-plugin and missing-autoload error; it is harmless and the README says to ignore it. Teammates must not commit a `project.godot` that drops those lines. If one slips through, the godot-ai MCP stops connecting after a pull: turn the plugin back on in Project > Project Settings > Plugins. Its export plugin leaves the helper autoload out of exported builds.
- **Web export settings to use:** Thread Support off (no SharedArrayBuffer needed), itch.io embed at 1280×720 with a fullscreen button.

---

## 4. The game

Minister Vex, a fictional politician with no party, wants to rule the world. He starts with Cascais. A chain of lies about a shark at the marina drains the town's colors until it is grey. You are the spy who follows the lies back to him. No time limit, no saving, no fail state.

Each phase is one case. Solving it teaches one media-literacy skill and brings one color back to the island.

| Phase | Color | Case | Skill | What returns on the island |
|---|---|---|---|---|
| Opening | all | A calm walk at the marina, then the shark alert, panic, a dropped phone | Get the magnifier | |
| 1 | Blue | The shark alert: who posted it? A lookalike account, made today | Check who posted it | Sea, blue roofs (spire, Town Hall, chapel) |
| 2 | Yellow | The shark photo: does it look real? The shark has fingers | Spot AI-made images | Beach sand, lamp light |
| 3 | Green | The bot swarm: who else is saying it? 48 accounts made today | Check who else is saying it | The forested hill, bushes |
| 4 | Red | The order from the top: who benefits? A receipt for M. Vex | Ask who benefits | Terracotta roofs |
| Finale | all | The Daily Tide exposes Vex | The four skills | Everything; white walls and paving warm up as each color returns |

The spy and UI markers are always in color.

### Mission placement (confirmed)

| Label | Building | Role | Node in `island.tscn` |
|---|---|---|---|
| O1 | Promenade, sea wall and beach | The calm walk and the alert; the dropped phone lands next to the spy | `NavRegion/Ground`, `NavRegion/Beach`, `Clues/DroppedPhone` |
| B1 | Long hall with the blue roof | Town Hall: closed, with the notice by its door (case 1); no room in play (its interior is unused since case 4 moved to the old hotel) | `B1_TownHall`, `Clues/Notice` |
| B2 | Large front building with the lamp post | House No. 7, where the fake account posts from: phase 2 interior | `B2_Cafe` (+ `B2_CafeAnnex`) |
| B3 | Row of three gabled houses | Plain houses (the middle one used to be the computer centre, hidden between its neighbours) | `B3_HouseC` (+ `B3_HouseA`, `B3_HouseB`) |
| B4 | Tall square building at the top | Old hotel: closed for the season | `B4_Hotel` |
| B5 | Bell tower with the blue spire, chapel | The bell tower is The Daily Tide (finale; locked until then); the siren sounds here in the opening. The chapel is not enterable. | `B5_BellTower`, `B5_Chapel` |
| B6 | Small house on the far left, with bushes | Computer centre: case 3 interior (in plain sight at the left corner) | `B6_ComputerCentre` |
| B7 | Narrow tower beside the café | Decorative | `B7_Tower` |

---

## 5. Core loop on the island

1. **Alert.** A new lie arrives on every phone (a notification card); the crowd reacts.
2. **Lead.** A glowing marker appears over the next building, with one line of lead text. People in the street say one line each when clicked.
3. **Walk and enter.** Click to walk there. Click the door: zoom, cutaway, dollhouse interior.
4. **Search.** Hold the magnifier: hidden clues glow inside the lens. Click one to collect it. Some clues are found on the phone itself: an account behind a post, a link on a notice, an odd detail spotted with the magnifier in a photo.
5. **Phone.** Every clue opens as a page on the spy's phone: a post, an account, a notice, a photo or a list. The counter shows how many are left.
6. **Post.** With every clue found, post a reply: pick the right one of 3. A wrong pick explains why, with no penalty.
7. **Solve.** Tip card, the phase color returns across the island, then the next lie and the next lead.

### Controls (desktop)

| Input | Action | Status |
|---|---|---|
| Left click on the ground or a building | Walk there (a building: walk to its side) | done |
| Mouse wheel | Zoom in and out | done |
| Left click on a door, an open building, a clue, a person or the doormat | Walk there and use it (people answer with one line) | done |
| Hold right mouse button or Space (or click the HUD magnifier) | Magnifier | done |
| P (or B), or the HUD button | Open the phone | done |
| Esc | Back or close on the phone, or leave a building | done |
| 1, 2, 3, 4 / 0 | Debug builds only: toggle blue, yellow, green, red / all colors | done |

---

## 6. Scenes to build

| Scene | Shows | Status |
|---|---|---|
| Main (`mechanics/main.tscn` + `main.gd`) | Island, interiors, UI layer; runs the whole flow | done |
| Island (`world/island.tscn`) | Grey-box island, spy, camera, click marker, lead marker, siren, crowd of 5, outdoor clues | done |
| Title (`ui/story/story.gd`) | "GREY TOWN" over the island in color | done |
| Opening (`main.gd` + `ui/story/story.gd`) | Playable: the calm walk at the marina, the shark alert card, panic, colors drain, the dropped phone | done |
| Interiors (`world/interiors/`) | House No. 7 (`house_no7.tscn`) and the computer centre (`computer_centre.tscn`): dollhouse rooms with furniture and clues. `townhall.tscn` and `hotel.tscn` are unused for now | done (grey box) |
| HUD (`ui/hud/hud.gd`) | Alert badge, lead, clue counter, messages, phone and magnifier buttons, place name and Leave | done |
| Phone (`ui/phone/phone.gd`, `ui/phone/photo_art.gd`) | Case file, one page per clue, photos to search with a lens, the reply to post | done |
| Board (`ui/multiplayer/board.gd`) | Multiplayer only: scrap cards, locked lines, wrong links bounce with their reason | done |
| Tip card (`ui/tip_card/tip_card.gd`) | The skill, one habit, "<Color> returns" | done |
| Finale (`main.gd` + `ui/story/story.gd`) | The Daily Tide front page, the town in full color, four skill badges, Play again | done |

---

## 7. Godot architecture

### Folders

Split by who works on it; the team guide (root `README.md`) says who edits what and how to avoid merge conflicts. Each art and content folder has its own `README.md`.

```
res://
  README.md                     team guide: folders, owners, rules for working together
  mechanics/                    PROGRAMMERS: the game code
    main.tscn, main.gd          root scene (Island + UI layer) and the game flow: title, calm walk and alert, cases, finale, input, phone, transitions
    autoload/                   color_fx.gd (grey to color), game_state.gd (phase, clues, case data), net.gd (multiplayer)
    actors/                     spy.tscn/.gd (the player), npc.gd (wander or walk a route, stare at phone, panic, one-line remarks)
    camera/                     camera_rig.gd (iso follow and zoom), magnifier_view.gd (the close-up)
    world/                      island.gd (navigation, siren, crowd, lead marker), crowd_director.gd (arrivals, escapes), boat.gd, building.tscn/.gd (@tool grey-box building),
                                prop.gd (@tool grey-box object), room.gd (@tool dollhouse room), interior.gd (room root), click_marker.gd
    clues/                      hidden_spot.gd (where a clue is found), lead_marker.gd (coral pin over the next lead)
    multiplayer/                match_director.gd, dev_bot.gd, tube_context.tres
  ui/                           UI DESIGNER (mockups) + PROGRAMMERS (code); see ui/README.md
    mockups/                    asset_exchange.html (send it to the designer), current/ screenshots, the designer's deliveries (.gdignore: not imported)
    tools/                      capture_screens.tscn (refreshes the screenshots and the page), asset_exchange_template.html
    common/                     ui_style.gd (palette, fonts, buttons), meter.gd
    hud/  phone/  story/  tip_card/  multiplayer/   one folder per screen (story = title, alert cards, front page, skills)
  world/                        LEVEL DESIGN
    island.tscn                 sea, hill, ground, buildings, props, spy, camera rig, crowd, siren, clues
    interiors/                  house_no7.tscn, computer_centre.tscn, townhall.tscn, hotel.tscn
  models/                       3D ARTISTS: .glb files in buildings/, characters/, props/, interiors/; see models/README.md
  art/                          ARTISTS
    materials/                  one shared material per palette color (m_*.tres), each with a color group
    shaders/                    greyable(.gdshaderinc), greyable_fade (cutaway), magnifier_lens
    textures/
  content/                      WRITERS: no Godot needed
    cases/                      opening.json, phase1.json ... phase4.json
    photos/                     (optional) real photos for the phone, <art>.png
    multiplayer/                vex_decoys.json
  audio/                        sfx/ (alert, big_alert, door, closed_door, grabbing, notification, transition), music/
  docs/                         plan.md (this file), multiplayer_plan.md
  addons/                       tube, webrtc_native (committed); godot_ai (local only)
```

### How the pieces work

- **Camera:** `CameraRig` (turned 45°) > `Pitch` (tilted 35.264°, true isometric) > orthographic `Camera3D`. The rig follows the spy smoothly. The mouse wheel changes the orthographic size between 10 and 34.
- **Island:** a `Node3D`. The walkable ground and beach are `StaticBody3D` on physics layer 1. The `NavigationRegion3D` bakes from layer-1 colliders when the game starts.
- **Building (`building.gd`, `@tool`):** generates its walls, windows, door, hip, gable, flat or spire roof, a collision box (layer 2) and a `NavigationObstacle3D` that cuts its footprint out of the navigation mesh. It exposes `building_id`, `display_name`, `enterable`, `unlock_phase`, `door_side` and `door_offset`, and `get_door_point()`. Enterable buildings also get a `Door` `Area3D` on layer 4, ready for M2. The generated nodes are never saved into the scene.
- **Spy (`spy.gd`):** a `Node3D` with a `NavigationAgent3D`. It moves along the path, snaps its feet to the ground, turns to face where it walks, and bobs. It emits `arrived`.
- **Physics layers:** 1 ground (walkable), 2 buildings, 4 interactables (doors, the interior doormat, people). Hidden spots are not physics objects: each frame of play `main.gd` projects each active `HiddenSpot` to the screen and the HUD draws a clickable marker for the ones inside the lens (and for obvious ones, like the dropped phone, without it).
- **Grey to color (`greyable.gdshader` and `ColorFX`):** every material is a `ShaderMaterial` with `albedo` and `color_group` (0 neutral, 1 blue, 2 yellow, 3 green, 4 red, 5 always in color). `ColorFX` loads everything in `res://art/materials/` and sets each material's `restore` from 0 (grey, slightly dark and cool) to 1 (full color). Call `ColorFX.set_restored(ColorFX.Group.BLUE, true)` to fade a color in. Neutral surfaces follow the average of the four colors. In the editor `restore` defaults to 1, so you see real colors while editing.
- **Cutaway:** the camera tweens to the building and zooms in while the `Roof` lifts and the `Roof` and `FrontWalls` fade (`Building.set_cutaway`). `GeometryInstance3D.transparency` does nothing in the Compatibility renderer, so fading swaps in a see-through copy of each material (`greyable_fade.gdshader`) and restores the original at full opacity. Buildings in front of it fade out completely (`Building.set_ghost`). Then a quick fade to dark, the interior scene is placed far from the island (z = 400) and the camera keeps zooming in. Leaving plays it backwards.
- **Interiors:** an `Interior` root, a `Room` (`NavigationRegion3D` that builds the floor, the two back walls, back-wall windows, the coral doormat exit and a backdrop, and bakes its walkable area at runtime), `Prop` furniture (children of the `Room`, cut out of the walkable area) and `HiddenSpot` clues. Each enterable `Building` points at its interior with `interior_scene`.
- **Game state:** the `GameState` autoload holds the phase (0 the calm walk, 1 to 4 cases, 5 finale) and the clues found, and loads `opening.json` and the case files. Clues marked `start` are found when the case starts (the post that arrives on the phone). The links are kept for multiplayer. No saving.
- **Flow (`main.gd`):** states TITLE, CUTSCENE, PLAY, INSIDE, BOARD (the phone, or the board in multiplayer), TRANSITION, VEX. It turns clicks into walking plus an action on arrival (door, clue, doormat), runs the magnifier, opens the phone, and plays the calm walk, the alert, the after-case sequence (color back, the next alert card, the next lead) and the finale with tweens. Each part of the story gives the passers-by new lines (`barks` in the case files, by NPC node name).
- **Phone (`phone.gd`):** opens on the case file or on one clue. Pages by `kind`: `post` (its account opens as a clue, its photo can be searched), `profile`, `note` (an optional `link` to another clue), `photo`, `list`. `PhotoArt` draws a placeholder picture (or loads `res://content/photos/<art>.png`) and, on the photo page, a lens that lights up the `spots` in a photo; a spot with a `clue` collects it. The post page shows the case's `post.choices`; the right one emits `posted`.
- **Case data:** one JSON file per phase in `content/cases/`. Hidden spots in the scenes reference scrap ids.

```json
{
  "phase": 1, "case": "The shark alert", "question": "Who posted it?",
  "building": "townhall",
  "lead": "Read the dropped phone. Then check who really posted the alert...",
  "alert": { "kicker": "NEW POST", "text": "...", "from": "..." },
  "intro_line": "A man shouts: \"Wait... was this posted by the official Town Hall?\"",
  "barks": { "Npc2": ["Wait... was this posted by the official Town Hall?"] },
  "scraps": [
    { "id": "fake_post", "kind": "post", "open": true, "account": "fake_account", "title": "The shark alert", "...": "..." },
    { "id": "fake_account", "kind": "profile", "location": "House No. 7, Rua do Farol", "...": "..." },
    { "id": "notice", "kind": "note", "link": { "label": "Look up @CascaisTownHall", "clue": "real_account" } },
    { "id": "real_account", "kind": "profile", "verified": true, "...": "..." }
  ],
  "post": { "prompt": "Everyone is sharing the shark alert. What do you post?",
            "choices": [ { "text": "Y'all, this is a fake account! ...", "right": true },
                         { "text": "SHARK AT THE MARINA!! Share this!!", "why": "Sharing it spreads the scare..." } ] },
  "verdict": "Fake account exposed",
  "skill": "Check who posted it",
  "habit": "Find the official account: the exact name, the check mark, and when it was made."
}
```

### Where the clues are

| Phase | Clue ids | Where |
|---|---|---|
| 1 | fake_post | The phone a passer-by drops next to the spy (shows without the magnifier, opens the phone) |
| 1 | fake_account | On the phone: the account name on the post |
| 1 | notice, real_account | Town Hall: the notice left of the door (magnifier); its link on the phone |
| 2 | shark_post, fingers | Arrives on the phone; the fingers are found with the lens on the photo |
| 2 | real_photo, ai_tool | House No. 7: the print on the desk, the laptop |
| 3 | trending, accounts, script, phone_farm | Arrives on the phone; computer centre: the left laptop, the whiteboard, the phone rack |
| 4 | vex_claim, piece_1 to piece_6 (the paper puzzle), the survey answers | Old hotel: the speech pieces; the five townspeople asked "are you afraid?" |

---

## 8. Spec for the 3D models

- **Format:** glTF binary (`.glb`) exported from Blender, one file per building, one for the island ground and one per interior. 1 unit = 1 meter, Y up.
- **Scale reference:** the spy is about 2 m tall. Grey-box sizes are in section 4's nodes: the café is 7 × 4.5 × 6 m plus its roof, the hotel 6 × 8 × 6 m, the bell tower 2.6 × 10 m plus a 4.5 m spire.
- **Origin:** the building's ground center (the middle of its footprint at floor level).
- **Front walls:** the camera looks from +X +Z. Split every enterable building into three objects named `BackWalls`, `FrontWalls` (the +X and +Z walls, door and windows) and `Roof`. The cutaway fades `Roof` and `FrontWalls`. Decorative buildings can be one object.
- **Materials and color groups:** paint in full color. Name each material with its group suffix so the import script can map it to the greyable shader: `_blue`, `_yellow`, `_green`, `_red`, `_neutral` (for example `roof_red`, `sea_blue`, `wall_neutral`). Plain colors or small textures, no PBR maps needed.
- **Low poly:** this runs in a browser. Aim for under about 5k triangles per building and under about 100k for the whole island.
- **Interiors:** one dollhouse room per enterable building, same angle, floor plus the two back walls, furniture as separate objects. Each hidden clue object separate and named `spot_<id>` (for example `spot_alert`).
- **Characters:** the spy and 2 or 3 crowd people, rigged, with idle and walk (crowd: a panic loop). Until then the grey-box spy stands in.
- **Dropping a model in:** put the `.glb` in `res://models/` (`buildings/`, `characters/`, `props/` or `interiors/`; the same spec, shorter, is in `models/README.md`), instance it as a child named `Model` of the matching building node in `island.tscn`. The grey box disappears and collision, navigation and the door keep working.

---

## 9. Two days

**Day 1**
- ~~Grey-box island, click to walk, camera~~ (done)
- One building with the zoom and cutaway into a grey-box interior (M2)
- Magnifier, hidden spots, scrap pickup, HUD (M3)
- Board: link, lock, bounce back (M4)
- Phase 1 end to end, grey to color, the opening (M5, M6)
- Web export test on itch.io, to catch problems early (M9, blocked: install the web export templates)

**Day 2**
- Drop in the 3D models as they arrive
- Interiors and case data for phases 2 to 4
- Lead markers, the Minister Vex money trail
- News finale, sound, polish
- Playtest the decoys and the reasons

**Biggest risk:** the 3D models arriving late or too heavy for the web. **Cut list:** no saves, no time controls, no live AI chat, no video, no extra phases, no roaming beyond the island.

---

## 10. Open questions

Questions 1 to 7 are answered (section 2). Still open; each has a default I use until you say otherwise. Defaults 8 to 11 are what is built now.

8. **Opening and finale.** In-engine on the island, or drawn stills like the storyboard? *Default: in-engine with overlay cards.*
9. ~~**Board.**~~ Answered: the phone replaces the board in solo; each case ends with a post, and a wrong pick only explains why.
10. **Minister Vex.** Keep the name and the cartoonish tone? *Default: keep.*
11. **Language.** English only, or Portuguese too? *Default: English only.*
12. **Sound.** Siren, footsteps, music: who provides them? *Default: free CC0 sounds on Day 2.*
13. ~~**Team and Git.**~~ Answered: folders by team (section 7), `tube` and `webrtc_native` committed, `godot_ai` left out (section 3).
14. **Hackathon.** Dates, demo time and judging criteria? *No default.*
15. **Models.** When will the first `.glb` arrive, and who exports them? *No default.*

---

## 11. Log

- **2026-12-05:** Godot MCP verified (godot-ai 4.4.2, Godot 4.7.2). Plan created. Decided: title Grey Town, walkable island, dollhouse interiors, full scope.
- **2026-12-05:** Questions 1 to 7 answered. Switched from layered PNGs to a 3D island with an orthographic iso camera and grey-box geometry until the models arrive.
- **2026-12-05:** M1 done. Grey-box island of 11 buildings laid out like the sketch, the spy walks by click with pathfinding around buildings, the beach is reachable, the camera follows and zooms. Grey-to-color shader and `ColorFX` working; tested grey and full color in the running game.
- **2026-12-05:** M2 to M8 done and played through in the running game: title, opening (and Skip), phase 1 outdoors and in the Town Hall, the magnifier (Space, right mouse, HUD button), clue pickup with walking, the board (wrong link bounces with its reason, right links lock), tip card, color return, leads for phases 2 to 4, all four interiors, the finale (front page, skills, Play again). No errors in the game log.
- **2026-12-05:** Not done yet: **M9 web export** (templates missing). When adding the Web preset, add `content/cases/*.json` and `content/multiplayer/*.json` to "Filters to export non-resource files", or the cases will not load in the browser. Also not done: sound (M10), the repository commit (not made; the work is on `main`, so a branch comes first).
- **2026-12-05:** On `feature/multiplayer`: 1v1 multiplayer MP0 to MP5 built and tested on desktop (details in [multiplayer_plan.md](multiplayer_plan.md)). Solo plays as before. Fixed a Solo bug: the spy could stall on the beach because the next path point sat 0.5 m higher and never counted as reached; `path_desired_distance` on the spy's NavigationAgent3D is now 1.0. The web export (M9) is still the blocker for testing multiplayer in browsers.
- **2026-12-05:** Magnifier close-up built (`mechanics/camera/magnifier_view.gd`, a `MagnifierView` camera in `main.tscn`). Dollhouse rooms now have one-sided front walls, a door and a ceiling that face in, so the close-up inside sees a closed room while the dollhouse camera outside still looks through. Tested in a separate game instance: the swoop in and out, turning, zoom, a clue collected from the close-up, walking in it, inside the Town Hall, the board cutting back, and a multiplayer bot match (the Spy's pings and Vex's view unchanged). No errors.
- **2026-12-05:** New story built (S1). Solo now starts with a playable calm walk at the marina; the shark alert fires after 16 s or 10 m, the crowd panics, colors drain, and a passer-by runs past and drops a phone by the spy. The phone (`ui/phone/phone.gd`, `ui/phone/photo_art.gd`) replaces the board in solo: case file, clue pages, the shark photo searched with a lens (the fin has fingers), and posting the right reply. New case files (`opening.json`, `phase1..4.json`) with alerts, intro lines and lines for each passer-by. Town Hall closed with a notice by its door; the café rebuilt as House No. 7; the laundromat rebuilt as the computer centre for cases 3 and 4; the hotel closed. The title loses the Multiplayer button. Played through in a separate game instance, title to skills: the walk, the alert, the dropped phone, the notice through the close-up lens, the account links, wrong and right posts, every tip card and color, the alert cards for cases 2 and 3, both rooms, the front page and the skills. No errors. Fixed along the way: the bell tower hid the notice from the camera (moved left of the door, on a wooden board), the fingers were too small to see, and props overlapped room windows.
- **2026-12-05:** Project split into team folders (T1): `mechanics/`, `ui/`, `world/`, `models/`, `art/`, `content/`, `audio/`, `docs/` (section 7). Moved with `git mv` so history follows each file, and every `res://` path rewritten; the room scenes are renamed to `house_no7.tscn` and `computer_centre.tscn`. Added the team guide (`README.md`) and notes for `ui/`, `models/`, `art/` and `content/`, plus empty folders for mockups, models, textures and music. `.gitignore` now lets `addons/webrtc_native/` in (desktop libraries only). Played the whole story again in a separate headless instance after the move: the same results as before the move, title to skills, no load or script errors. Decided afterwards: `godot_ai` stays out of the repo; the README tells teammates the missing-plugin error is expected and not to commit its removal from `project.godot`.
- **2026-12-05:** Playtest with real clicks: case 1 could be finished, but a player got stuck at 3 of 4 clues. The fourth (the real Town Hall account) is behind the notice's link on the phone, and the phone said "search the town with your magnifier", which sent them back outside. Fixed: the case file marks pages that still lead to a clue (NEW LEAD) and says how many clues are on the phone and how many in town; links to unfound clues are coral; finding the notice says it leads to another clue (`GameState.open_leads`). Replayed case 1 with real clicks after the fix. Seen in the same playtest, not fixed yet: the lead's coral pin can sit behind the lead banner when the building is up the screen, the clue marker moves while the magnifier swoops in (an early click misses), and the "Found" label is huge in the close-up.
- **2026-12-05:** UI exchange page for the designer: `ui/mockups/asset_exchange.html`, built by `ui/tools/capture_screens.tscn` (19 screens captured at 1920×1080 into `ui/mockups/current/`). See `ui/README.md`. Tested in a browser: drop, paste, notes, compare viewer, filters, kept after a reload, and the .zip (entries and CRCs checked). Fixed on the way: the filters hid nothing, and the bottom bar read "No new files yetnull". "Save into project folder" only shows in Chrome and Edge.
- **2026-12-06:** Players got stuck walking: next to the grandma by the Computer centre, in the Chapel corner (upper right), and against an invisible wall beside Lamp 1 on the promenade. Cause: the WASD step asked the navigation map for the closest point to a point on the ground, but the baked walkable area floats 0.25 to 0.5 m above the ground and its polygons tilt a little, so along seams the closest point jumped to the next polygon and the step was refused. That left thin invisible walls from building corners to the island's edge (107 blocked spots), and some door steps (the Computer centre's, the Chapel's) counted as off the area, so a spy stepping out there could not move at all. The lamps themselves block nothing. Fixed in `spy.gd`: the step now asks along an upright line (`Spy.is_walkable`, `off_walkable`), and a spy off the walkable area may always step closer to it. Also: a click on a person standing in front of an open door goes on to the door (the grandma stood in front of the Computer centre's, so the click only made her talk). Checked headless with the game's own key and click input: the old code failed 10 of 11 checks (door click, walking away from the Computer centre door, past Lamp 1, from Lamp 2, behind the Town Hall, the Chapel door, beside the grandma), the new code passes all 11.
- **2026-12-06:** After the walking fix the spy could reach the back of the map (behind the Chapel, the Town Hall and the hotel, and the west edge). The hedges meant to close those ways (H3_WestSide, H5_EastSide) stop about a metre short of the island's edge; the old invisible walls had happened to cover both gaps. Closed them with two short hedges, `H3c_WestEdge` and `H5b_EastEdge`. The back strip, the west column, the Chapel lane and the area behind the Chapel are now out of reach; every crowd spawn still reaches the stairs and the town. Still reachable but hidden behind buildings, left open (decided): the lane behind the Computer centre (Npc5 and Npc7, needed for the case 4 survey), the notice alley, and the spots behind the cafe building and the bell tower. Street lamps now block their post: `Island._block_lamps` carves a ring (`LAMP_BLOCK_RADIUS` 0.55 m, uneven to about 0.2 to 0.65 m because the area is baked in 25 cm cells) around every Props child with a `StreetLamp` model. They never had a collision before; the "big collision" was the invisible wall beside Lamp 1. The grandma (Npc12) moved next to the grandpa, off the Computer centre's door. Headless play test: 15 of 15 checks pass (door click, walking off the door step, past both lamps, both gaps closed, both lamps stop the spy).
