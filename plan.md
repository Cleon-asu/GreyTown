# Grey Town: game plan and status

**Last updated:** 2026-12-05 (M2 to M8; multiplayer MP0 to MP5)
**Engine:** Godot 4.7.2, GDScript, GL Compatibility renderer
**Target:** web build on itch.io, played in a desktop browser
**Multiplayer:** 1v1 mode (The Spy vs. Minister Vex) on `feature/multiplayer`, tracked in [multiplayer_plan.md](multiplayer_plan.md)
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
| M4 | Evidence board: click two scraps to link, lock or bounce back with a reason | **done** |
| M5 | Tip card, color returns on the island, next lead marker | **done** |
| M6 | Phase 1 complete end to end, with the opening | **done** |
| M7 | Phases 2, 3 and 4: interiors, scraps and case data | **done** |
| M8 | News finale | **done** |
| M9 | Web export uploaded to itch.io and tested in a browser | blocked (web export templates not installed) |
| M10 | Polish and playtest: decoys, reasons, sound | todo |
| ART | Swap the grey-box buildings for the real 3D models | blocked (models not delivered yet) |
| MP | Multiplayer 1v1 (see [multiplayer_plan.md](multiplayer_plan.md)) | in progress (MP0 to MP5 done; web test and balance left) |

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
| 2026-12-05 | Mission placement as in section 4 (question 1). |
| 2026-12-05 | The player is the storyboard spy: teal coat, coral scarf, dark hat (question 2). |
| 2026-12-05 | The target art style is the render (third reference image): white walls, terracotta and blue roofs, a forested hill, a sandy beach (question 3). |
| 2026-12-05 | Color mapping as in section 4. The models are painted in full color and the game greys them (question 4). |
| 2026-12-05 | The magnifier also works outdoors (question 5). |
| 2026-12-05 | NPCs: a looping crowd plus a few one-line remarks, no dialogue trees (question 6). |
| 2026-12-05 | Buildings with no mission are decorative, with a locked door and a one-line message (question 7). |
| 2026-12-05 | The title shows the town in full color. The opening drains it to grey (siren, fake alert, panic), then "You are the spy". Skippable. |
| 2026-12-05 | Entering a building also fades out the buildings standing between it and the camera (the bell tower hid the Town Hall). The Town Hall door moved 2 m left so it shows from the street. |
| 2026-12-05 | The magnifier is held with Space or the right mouse button, or switched on and off with the HUD button. Clues show only inside the lens. Clicking a clue walks the spy to it and collects it. |
| 2026-12-05 | Clicking anywhere on a building the spy may enter takes the spy to its door and inside. Clicking near its door does the same. |
| 2026-12-05 | After a case: tip card, the spy steps out, the camera pulls back, the color fades in over the island, then the camera shows the next lead. |

**Assumed until you say otherwise:**

- The storyboard's separate city map with pins is dropped. The next lead is a glowing marker over a building on the island, with one line of lead text.
- The storyboard's walkable side-view scenes are replaced by the island plus the dollhouse interiors.
- Case data stays in JSON as in the storyboard, but hidden spots are placed by hand in the Godot editor and referenced by id.
- Questions 8 to 12 use their defaults (section 10).

---

## 3. Godot setup

- **godot-ai MCP: active.** Server and plugin 4.4.2, connected to the editor session `great-town` (Godot 4.7.2-stable, official build).
- **Project settings (done):** main scene `res://scenes/main.tscn`, autoload `ColorFX`, base resolution 1920×1080 (a 1280×720 window when run from the editor), 2× MSAA, GL Compatibility renderer (the right one for web).
- **Missing: web export templates.** None are installed for 4.7.2. In the editor: Editor > Manage Export Templates > Download and Install. Then add a Web export preset (Project > Export).
- **Risk: the `addons/` folder is in `.gitignore`**, but `project.godot` enables the godot_ai plugin and its `_mcp_game_helper` autoload. A teammate who clones the repo gets a missing-autoload error. Either commit the addon or have every developer install it (question 13). Leave the helper autoload out of the release web build.
- **Web export settings to use:** Thread Support off (no SharedArrayBuffer needed), itch.io embed at 1280×720 with a fullscreen button.

---

## 4. The game

Minister Vex, a fictional politician with no party, wants to rule the world. He starts with this little seaside town. A chain of lies drains its colors until it is grey. You are the spy who works back from the first fake alert to him.

Each phase is one case. Solving it teaches one media-literacy skill and brings one color back to the island.

| Phase | Color | Case | Skill | What returns on the island |
|---|---|---|---|---|
| Opening | none | Calm, siren, panic | Get the magnifier | |
| 1 | Blue | Fake emergency alert: who sent it? | Check the sender and the official channel | Sea, blue roofs (spire, Town Hall, chapel) |
| 2 | Yellow | AI-generated flood photo: does it look real? | Spot AI image glitches | Beach sand, lamp light |
| 3 | Green | Bot swarm: who else is saying it? | Spot coordinated accounts | The forested hill, bushes |
| 4 | Red | The order from the top: who benefits? | Ask who benefits, follow the money | Terracotta roofs |
| Finale | all | The news breaks | | Everything; white walls and paving warm up as each color returns |

The spy and UI markers are always in color.

### Mission placement (confirmed)

| Label | Building | Role | Node in `island.tscn` |
|---|---|---|---|
| O1 | Promenade, sea wall and beach | Phase 1 outdoor clues: the panicking crowd, a phone showing the alert | `NavRegion/Ground`, `NavRegion/Beach` |
| B1 | Long hall with the blue roof | Town Hall: phase 1 interior | `B1_TownHall` |
| B2 | Large front building with the lamp post | Café with a terrace: phase 2 interior | `B2_Cafe` (+ `B2_CafeAnnex`) |
| B3 | Row of three gabled houses | Laundromat back room: phase 3 interior | `B3_Laundromat` (+ `B3_HouseA`, `B3_HouseB`) |
| B4 | Tall square building at the top | Old hotel office: phase 4 interior | `B4_Hotel` |
| B5 | Bell tower with the blue spire, chapel | The siren sounds here in the opening. Not enterable. | `B5_BellTower`, `B5_Chapel` |
| B6 | Small house on the far left, with bushes | The Daily Tide newspaper: finale | `B6_Newspaper` |
| B7 | Narrow tower beside the café | Decorative | `B7_Tower` |

---

## 5. Core loop on the island

1. **Lead.** A glowing marker appears over the next building, with one line of lead text.
2. **Walk.** Click to walk there. The alert mood stays on: a pulsing siren light, a crowd running in a loop.
3. **Enter.** Click the door. Zoom, cutaway, dollhouse interior.
4. **Search.** Hold the magnifier: hidden spots glow. Click a spot to collect its scrap (4 or 5 per case, some are decoys).
5. **Board.** Click two scraps to link them. A right link locks in. A wrong link bounces back with a one-line reason and no penalty.
6. **Solve.** When every right link is found: tip card, then the phase color returns across the island, then the next lead.

### Controls (desktop)

| Input | Action | Status |
|---|---|---|
| Left click on the ground or a building | Walk there (a building: walk to its side) | done |
| Mouse wheel | Zoom in and out | done |
| Left click on a door, an open building, a clue, a person or the doormat | Walk there and use it (people answer with one line) | done |
| Hold right mouse button or Space (or click the HUD magnifier) | Magnifier | done |
| B, or the HUD button | Open the board | done |
| Esc | Close a panel, or leave a building | done |
| 1, 2, 3, 4 / 0 | Debug builds only: toggle blue, yellow, green, red / all colors | done |

---

## 6. Scenes to build

| Scene | Shows | Status |
|---|---|---|
| Main (`scenes/main.tscn` + `main.gd`) | Island, interiors, UI layer; runs the whole flow | done |
| Island (`scenes/island/island.tscn`) | Grey-box island, spy, camera, click marker, lead marker, siren, crowd of 5, outdoor clues | done |
| Title (`ui/story.gd`) | "GREY TOWN" over the island in color | done |
| Opening (`main.gd` + `ui/story.gd`) | Calm, siren and fake alert, panic, colors drain, then "You are the spy" with the controls. Skippable | done |
| Interiors (`scenes/interiors/`) | Town Hall, café, laundromat back room, hotel office: dollhouse rooms with furniture and clues | done (grey box) |
| HUD (`ui/hud.gd`) | Alert badge, lead, scrap counter, messages, board and magnifier buttons, place name and Leave | done |
| Board (`ui/board.gd`) | Scrap cards, locked lines, wrong links bounce with their reason, Close the case | done |
| Tip card (`ui/tip_card.gd`) | The skill, one habit, "<Color> returns" | done |
| Finale (`main.gd` + `ui/story.gd`) | The Daily Tide front page, the town in full color, four skill badges, Play again | done |

---

## 7. Godot architecture

### Folders

```
res://
  scenes/
    main.tscn                   root: Island + UI layer
    main.gd                     game flow: title, opening, cases, finale, input, transitions
    island/island.tscn          sea, hill, ground, buildings, props, spy, camera rig, crowd, siren, clues
    island/island.gd            bakes navigation, siren, crowd mode, lead marker
    island/building.tscn/.gd    @tool grey-box building (see below)
    island/camera_rig.gd        iso camera follow and zoom
    island/click_marker.gd      pulsing ring at the walk target
    actors/spy.tscn/.gd         the player
    actors/npc.gd               a townsperson: stroll, stare at phone, panic; one-line remarks
    interiors/room.gd           @tool dollhouse room: floor, back walls, doormat exit, walkable area
    interiors/interior.gd       root of an interior scene (camera zoom, welcome line)
    interiors/*.tscn            townhall, cafe, laundromat, hotel
    props/prop.gd               @tool grey-box object (box, cylinder, sphere)
    props/hidden_spot.gd        where a scrap is found (scrap_id, phase)
    props/lead_marker.gd        coral pin and door ring over the next lead
    ui/                         ui_style, hud, board, tip_card, story
  scripts/autoload/color_fx.gd  grey to color
  scripts/autoload/game_state.gd  phase, scraps found, links found, case data
  shaders/greyable.gdshader(inc)  every material uses it; greyable_fade for the cutaway
  shaders/magnifier_lens.gdshader the lens overlay
  materials/                    one shared material per palette color (m_*.tres)
  data/cases/                   phase1.json ... phase4.json
  models/                       (ART) the delivered .glb files
  audio/  fonts/
```

### How the pieces work

- **Camera:** `CameraRig` (turned 45°) > `Pitch` (tilted 35.264°, true isometric) > orthographic `Camera3D`. The rig follows the spy smoothly. The mouse wheel changes the orthographic size between 10 and 34.
- **Island:** a `Node3D`. The walkable ground and beach are `StaticBody3D` on physics layer 1. The `NavigationRegion3D` bakes from layer-1 colliders when the game starts.
- **Building (`building.gd`, `@tool`):** generates its walls, windows, door, hip, gable, flat or spire roof, a collision box (layer 2) and a `NavigationObstacle3D` that cuts its footprint out of the navigation mesh. It exposes `building_id`, `display_name`, `enterable`, `unlock_phase`, `door_side` and `door_offset`, and `get_door_point()`. Enterable buildings also get a `Door` `Area3D` on layer 4, ready for M2. The generated nodes are never saved into the scene.
- **Spy (`spy.gd`):** a `Node3D` with a `NavigationAgent3D`. It moves along the path, snaps its feet to the ground, turns to face where it walks, and bobs. It emits `arrived`.
- **Physics layers:** 1 ground (walkable), 2 buildings, 4 interactables (doors, the interior doormat, people). Hidden spots are not physics objects: while the magnifier is on, `main.gd` projects each active `HiddenSpot` to the screen and the HUD draws a clickable marker for the ones inside the lens.
- **Grey to color (`greyable.gdshader` and `ColorFX`):** every material is a `ShaderMaterial` with `albedo` and `color_group` (0 neutral, 1 blue, 2 yellow, 3 green, 4 red, 5 always in color). `ColorFX` loads everything in `res://materials/` and sets each material's `restore` from 0 (grey, slightly dark and cool) to 1 (full color). Call `ColorFX.set_restored(ColorFX.Group.BLUE, true)` to fade a color in. Neutral surfaces follow the average of the four colors. In the editor `restore` defaults to 1, so you see real colors while editing.
- **Cutaway:** the camera tweens to the building and zooms in while the `Roof` lifts and the `Roof` and `FrontWalls` fade (`Building.set_cutaway`). `GeometryInstance3D.transparency` does nothing in the Compatibility renderer, so fading swaps in a see-through copy of each material (`greyable_fade.gdshader`) and restores the original at full opacity. Buildings in front of it fade out completely (`Building.set_ghost`). Then a quick fade to dark, the interior scene is placed far from the island (z = 400) and the camera keeps zooming in. Leaving plays it backwards.
- **Interiors:** an `Interior` root, a `Room` (`NavigationRegion3D` that builds the floor, the two back walls, back-wall windows, the coral doormat exit and a backdrop, and bakes its walkable area at runtime), `Prop` furniture (children of the `Room`, cut out of the walkable area) and `HiddenSpot` clues. Each enterable `Building` points at its interior with `interior_scene`.
- **Game state:** the `GameState` autoload holds the phase (0 opening, 1 to 4 cases, 5 finale), the scraps found and the links found, and loads the case files. No saving.
- **Flow (`main.gd`):** states TITLE, CUTSCENE, PLAY, INSIDE, BOARD, TRANSITION. It turns clicks into walking plus an action on arrival (door, clue, doormat), runs the magnifier, opens the board, and plays the opening, the after-case sequence and the finale with tweens.
- **Case data:** one JSON file per phase in `data/cases/`. Hidden spots in the scenes reference scrap ids.

```json
{
  "phase": 1, "case": "Fake emergency alert", "question": "Who sent it?",
  "building": "townhall",
  "lead": "Who sent the alert? Search the promenade, then the Town Hall.",
  "scraps": [
    { "id": "alert",    "title": "The alert",        "detail": "Sent by number 7702" },
    { "id": "crowd",    "title": "Crowd footage",    "detail": "People running",
      "nope": "Real footage, but it says nothing about who sent the alert." }
  ],
  "links": [ ["alert", "townhall", "7702 is not the town's real sender."] ],
  "verdict": "Fake alert exposed",
  "skill": "Check the sender and the official channel",
  "habit": "Compare the sender and the link with the real ones."
}
```

### Where the clues are

| Phase | Scrap ids (decoy in italics) | Where |
|---|---|---|
| 1 | alert, *crowd* | Island: a dropped phone on the promenade, the person filming on the beach |
| 1 | townhall, official | Town Hall: the clerk's monitor, the notice board |
| 2 | photo, sign, hand, *weather* | Café: the TV, a printout on a table, a phone on a table, the newspaper on the counter |
| 3 | hashtag, posts, maria, joao, *baker* | Laundromat: a laptop, the printouts, two phones on the rack, a phone on a washer |
| 4 | invoice, payment, seafront, fund, *speech* | Hotel office: the desk, the filing cabinet, the brass plaque, the safe, the TV |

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
- **Dropping a model in:** put the `.glb` in `res://models/`, instance it as a child named `Model` of the matching building node in `island.tscn`. The grey box disappears and collision, navigation and the door keep working.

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
9. **Board.** Click two scraps, or drag a thread? Wrong links: free bounce, or a small cost? *Default: click two, free bounce.*
10. **Minister Vex.** Keep the name and the cartoonish tone? *Default: keep.*
11. **Language.** English only, or Portuguese too? *Default: English only.*
12. **Sound.** Siren, footsteps, music: who provides them? *Default: free CC0 sounds on Day 2.*
13. **Team and Git.** How many people work in Godot at the same time? Commit the godot_ai addon or not? *No default: needed before a teammate clones the repo.*
14. **Hackathon.** Dates, demo time and judging criteria? *No default.*
15. **Models.** When will the first `.glb` arrive, and who exports them? *No default.*

---

## 11. Log

- **2026-12-05:** Godot MCP verified (godot-ai 4.4.2, Godot 4.7.2). Plan created. Decided: title Grey Town, walkable island, dollhouse interiors, full scope.
- **2026-12-05:** Questions 1 to 7 answered. Switched from layered PNGs to a 3D island with an orthographic iso camera and grey-box geometry until the models arrive.
- **2026-12-05:** M1 done. Grey-box island of 11 buildings laid out like the sketch, the spy walks by click with pathfinding around buildings, the beach is reachable, the camera follows and zooms. Grey-to-color shader and `ColorFX` working; tested grey and full color in the running game.
- **2026-12-05:** M2 to M8 done and played through in the running game: title, opening (and Skip), phase 1 outdoors and in the Town Hall, the magnifier (Space, right mouse, HUD button), clue pickup with walking, the board (wrong link bounces with its reason, right links lock), tip card, color return, leads for phases 2 to 4, all four interiors, the finale (front page, skills, Play again). No errors in the game log.
- **2026-12-05:** Not done yet: **M9 web export** (templates missing). When adding the Web preset, add `data/cases/*.json` and `data/multiplayer/*.json` to "Filters to export non-resource files", or the cases will not load in the browser. Also not done: sound (M10), the repository commit (not made; the work is on `main`, so a branch comes first).
- **2026-12-05:** On `feature/multiplayer`: 1v1 multiplayer MP0 to MP5 built and tested on desktop (details in [multiplayer_plan.md](multiplayer_plan.md)). Solo plays as before. Fixed a Solo bug: the spy could stall on the beach because the next path point sat 0.5 m higher and never counted as reached; `path_desired_distance` on the spy's NavigationAgent3D is now 1.0. The web export (M9) is still the blocker for testing multiplayer in browsers.
- **2026-12-05:** Magnifier close-up built (`scenes/island/magnifier_view.gd`, a `MagnifierView` camera in `main.tscn`). Dollhouse rooms now have one-sided front walls, a door and a ceiling that face in, so the close-up inside sees a closed room while the dollhouse camera outside still looks through. Tested in a separate game instance: the swoop in and out, turning, zoom, a clue collected from the close-up, walking in it, inside the Town Hall, the board cutting back, and a multiplayer bot match (the Spy's pings and Vex's view unchanged). No errors.
