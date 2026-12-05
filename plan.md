# Grey Town: game plan and status

**Last updated:** 2026-12-05
**Engine:** Godot 4.7.2, GDScript, GL Compatibility renderer
**Target:** web build on itch.io, played in a desktop browser
**Source:** storyboard `cascais-spy-storyboard-A3.html` (Version A, v3), adapted here to one isometric 3D island

Status legend: `todo` · `in progress` · `done` · `blocked (why)`

---

## 1. Status at a glance

| # | Milestone | Status |
|---|---|---|
| M0 | Project setup: Godot MCP, folders, main scene, web export preset | in progress (web export templates still missing) |
| M1 | Island: grey-box 3D layout, iso camera, click to walk with pathfinding, camera follow | **done** |
| M2 | Buildings: door click, zoom plus cutaway transition, dollhouse interior, exit | todo |
| M3 | Magnifier: hold to reveal hidden spots, click to collect scraps, HUD counter | todo |
| M4 | Evidence board: click two scraps to link, lock or bounce back with a reason | todo |
| M5 | Tip card, color returns on the island, next lead marker | in progress (grey-to-color shader and ColorFX done) |
| M6 | Phase 1 complete end to end, with the opening | todo |
| M7 | Phases 2, 3 and 4: interiors, scraps and case data | todo |
| M8 | News finale | todo |
| M9 | Web export uploaded to itch.io and tested in a browser | todo |
| M10 | Polish and playtest: decoys, reasons, sound | todo |
| ART | Swap the grey-box buildings for the real 3D models | blocked (models not delivered yet) |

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
| 2026-12-05 | Mission placement as in section 4 (question 1). |
| 2026-12-05 | The player is the storyboard spy: teal coat, coral scarf, dark hat (question 2). |
| 2026-12-05 | The target art style is the render (third reference image): white walls, terracotta and blue roofs, a forested hill, a sandy beach (question 3). |
| 2026-12-05 | Color mapping as in section 4. The models are painted in full color and the game greys them (question 4). |
| 2026-12-05 | The magnifier also works outdoors (question 5). |
| 2026-12-05 | NPCs: a looping crowd plus a few one-line remarks, no dialogue trees (question 6). |
| 2026-12-05 | Buildings with no mission are decorative, with a locked door and a one-line message (question 7). |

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
| Left click on a door or spot | Walk there and use it | todo (M2, M3) |
| Hold right mouse button or Space | Magnifier | todo (M3) |
| B, or the HUD button | Open the board | todo (M4) |
| Esc | Close a panel, or leave a building | todo (M2) |
| 1, 2, 3, 4 / 0 | Debug builds only: toggle blue, yellow, green, red / all colors | done |

---

## 6. Scenes to build

| Scene | Shows | Status |
|---|---|---|
| Main (`scenes/main.tscn`) | Island plus a UI layer | done (UI empty) |
| Island (`scenes/island/island.tscn`) | Grey-box island, spy, camera, click marker | done |
| Title | Logo over the grey island | todo |
| Opening | Calm, siren, panic, then "you are the spy" (in-engine on the island, skippable) | todo |
| Interiors (4) | Dollhouse room, hidden spots, exit door | todo |
| Board (overlay) | Scrap cards, locked lines, progress, one-line message | todo |
| Tip card (overlay) | The skill, one habit, the color that returns | todo |
| Finale | Newspaper front page, the island in full color, four skill badges | todo |

---

## 7. Godot architecture

### Folders

```
res://
  scenes/
    main.tscn                   root: Island + UI layer
    island/island.tscn          sea, hill, ground, buildings, props, spy, camera rig
    island/island.gd            bakes navigation, turns clicks into walk targets
    island/building.tscn/.gd    @tool grey-box building (see below)
    island/camera_rig.gd        iso camera follow and zoom
    island/click_marker.gd      pulsing ring at the walk target
    actors/spy.tscn/.gd         the player
    interiors/                  (M2) townhall, cafe, laundromat, hotel, newspaper
    ui/                         (M3+) hud, board, tip_card, title, opening, finale
  scripts/autoload/color_fx.gd  grey to color
  shaders/greyable.gdshader     every material uses it
  materials/                    one shared material per palette color (m_*.tres)
  data/cases/                   (M4) phase1.json ... phase4.json
  models/                       (ART) the delivered .glb files
  audio/  fonts/
```

### How the pieces work

- **Camera:** `CameraRig` (turned 45°) > `Pitch` (tilted 35.264°, true isometric) > orthographic `Camera3D`. The rig follows the spy smoothly. The mouse wheel changes the orthographic size between 10 and 34.
- **Island:** a `Node3D`. The walkable ground and beach are `StaticBody3D` on physics layer 1. The `NavigationRegion3D` bakes from layer-1 colliders when the game starts.
- **Building (`building.gd`, `@tool`):** generates its walls, windows, door, hip, gable, flat or spire roof, a collision box (layer 2) and a `NavigationObstacle3D` that cuts its footprint out of the navigation mesh. It exposes `building_id`, `display_name`, `enterable`, `unlock_phase`, `door_side` and `door_offset`, and `get_door_point()`. Enterable buildings also get a `Door` `Area3D` on layer 4, ready for M2. The generated nodes are never saved into the scene.
- **Spy (`spy.gd`):** a `Node3D` with a `NavigationAgent3D`. It moves along the path, snaps its feet to the ground, turns to face where it walks, and bobs. It emits `arrived`.
- **Physics layers:** 1 ground (walkable), 2 buildings, 4 interactables (doors, hidden spots).
- **Grey to color (`greyable.gdshader` and `ColorFX`):** every material is a `ShaderMaterial` with `albedo` and `color_group` (0 neutral, 1 blue, 2 yellow, 3 green, 4 red, 5 always in color). `ColorFX` loads everything in `res://materials/` and sets each material's `restore` from 0 (grey, slightly dark and cool) to 1 (full color). Call `ColorFX.set_restored(ColorFX.Group.BLUE, true)` to fade a color in. Neutral surfaces follow the average of the four colors. In the editor `restore` defaults to 1, so you see real colors while editing.
- **Cutaway (M2, planned):** tween the camera to the door and zoom in, fade the building's `Roof` and `FrontWalls` (a temporary per-building material override), then cross-fade to the interior scene. Leaving plays it backwards.
- **Game state (M3, planned):** a `GameState` autoload for the current phase, scraps collected, links found and colors restored. No saving.
- **Case data (M4, planned):** one JSON file per phase, close to the storyboard's format:

```json
{
  "phase": 1, "color": "blue", "building": "townhall",
  "scraps": [
    { "id": "alert",    "title": "The alert",        "detail": "Sender 7702" },
    { "id": "townhall", "title": "Town hall alerts", "detail": "Sender TOWNHALL" },
    { "id": "official", "title": "Official channel", "detail": "No notice today" },
    { "id": "crowd",    "title": "Crowd footage",    "detail": "People running",
      "nope": "Real footage, but it says nothing about who sent the alert." }
  ],
  "links": [
    ["alert", "townhall", "7702 is not the town's real sender."],
    ["alert", "official", "The official channel says nothing."]
  ],
  "verdict": "Fake alert exposed",
  "skill": "Check the sender and the official channel",
  "habit": "Compare sender and link with the real ones.",
  "lead": { "building": "cafe", "text": "The alert quoted a photo." }
}
```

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
- Web export test on itch.io, to catch problems early (M9)

**Day 2**
- Drop in the 3D models as they arrive
- Interiors and case data for phases 2 to 4
- Lead markers, the Minister Vex money trail
- News finale, sound, polish
- Playtest the decoys and the reasons

**Biggest risk:** the 3D models arriving late or too heavy for the web. **Cut list:** no saves, no time controls, no live AI chat, no video, no extra phases, no roaming beyond the island.

---

## 10. Open questions

Questions 1 to 7 are answered (section 2). Still open; each has a default I use until you say otherwise.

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
