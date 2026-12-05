# Grey Town

A 2.5D isometric spy game about media literacy, made in **Godot 4.7.2** (GL Compatibility) for a web build on itch.io. Minister Vex spreads lies about a shark in Cascais; the spy follows them back to him. Each exposed fake teaches one skill and brings one color back to the town.

## Getting started

1. Install **Godot 4.7.2** (standard build, not .NET).
2. Clone the repo and open `project.godot` in Godot.
3. Press **F5** to play. The main scene is `mechanics/main.tscn`.

**Expected errors about `godot_ai`.** `project.godot` turns on the `godot_ai` plugin and its `_mcp_game_helper` autoload, but that plugin is not in the repo (it is a local tool that connects Claude to the editor). Without it, Godot says the plugin or the autoload is missing. Ignore it: the game runs normally. **Do not commit changes that remove `godot_ai` from `project.godot`**: if Godot drops those lines, leave that change out of your commit.

The status of the project, the decisions and the to-do list live in [docs/plan.md](docs/plan.md).

## Folders and who works where

| Folder | What is inside | Who edits it |
|---|---|---|
| `mechanics/` | The game code: the main flow (`main.tscn`, `main.gd`), the spy and the people, the camera and the magnifier, buildings, rooms, clues, the autoloads (`GameState`, `ColorFX`, `Net`), multiplayer | Programmers |
| `ui/` | The screens: the phone, the HUD, the title, the news front page and the skills (`story/`), the tip card, the multiplayer panels. `ui/mockups/` holds the designer's PNGs | UI designer (mockups), programmers (code) |
| `world/` | The level scenes: `island.tscn` (where every building, prop, person and clue stands) and the rooms in `interiors/` | Level design |
| `models/` | The 3D models (`.glb`): buildings, characters, props, interiors. See [models/README.md](models/README.md) | 3D artists |
| `art/` | Materials (the palette and its color groups), shaders, textures. See [art/README.md](art/README.md) | Artists, tech art |
| `content/` | The story text: the case files (JSON), the photos shown on the phone, Minister Vex's decoys. See [content/README.md](content/README.md) | Writers, game design |
| `audio/` | Sound effects (`sfx/`) and music (`music/`) | Sound |
| `docs/` | The plan and the multiplayer plan | Everyone |
| `addons/` | Plugins: `tube` and `webrtc_native` (multiplayer). `godot_ai` (the Claude/MCP bridge) is local only and not in the repo (see Getting started) | Leave alone |

## Working together without conflicts

- **One person per scene file at a time.** `.tscn` files are text, but two people editing the same one merge badly. The busy ones are `world/island.tscn` and `mechanics/main.tscn`: say in the team chat before you change them.
- **Move and rename files inside Godot** (FileSystem dock), never in Explorer or Finder. Godot then fixes every reference to the file.
- **One branch per task**, merged through a pull request. Keep each one small.
- **Story text needs no Godot.** Lines, clues, posts and tip cards are in `content/cases/*.json`; edit them in any text editor.
- **UI designer:** works from `ui/mockups/asset_exchange.html`, one page with a screenshot of every screen and a box to drop the new version; it downloads a .zip to unzip into `ui/mockups/` (see [ui/README.md](ui/README.md)). A programmer builds the design in `ui/<screen>/`.
- **3D artists:** export `.glb` files into `models/` following [models/README.md](models/README.md); a level designer places them in `world/`.
