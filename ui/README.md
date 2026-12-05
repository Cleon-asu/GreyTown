# UI

The screens are built in code (GDScript), one folder per screen:

| Screen | Code |
|---|---|
| The phone: case file, clue pages, photos with the lens, posting the reply | `phone/phone.gd`, `phone/photo_art.gd` |
| HUD: alert badge, lead, clue counter, messages, phone and magnifier buttons | `hud/hud.gd` |
| Title, captions, alert notifications, the news front page, the four skills | `story/story.gd` |
| Tip card after each case | `tip_card/tip_card.gd` |
| Multiplayer only: evidence board, lobby, Minister Vex's HUD | `multiplayer/` |
| Shared colors, fonts, buttons and panels | `common/ui_style.gd` |

## For the UI designer: the exchange page

Send the designer **`mockups/asset_exchange.html`**: one file, no account, works offline. It shows a screenshot of every screen (the phone pages, the HUD, the alert, the tip card, the news front page, the skills, the phone's photos), with a box next to each one.

1. The designer drops a new version on a screen's box (or pastes it with Ctrl+V), adds a note if needed, and can compare it with the current screen with a slider.
2. **Download package** makes a .zip; the designer sends it back. Unzip it into `ui/mockups/`: each screen has a folder, each delivery a dated folder inside it (`mockups/phone_case_file/2026-12-05_1430/...`), with the designer's `notes.md`.
3. In Chrome or Edge, with the repo on their machine, **Save into project folder** writes the same files straight into `ui/mockups/`.
4. A programmer builds the new design in the screen's code.

Drawing guide for the designer:
- Full screens at **1920 × 1080** (the game's base size; it scales down to fit the window).
- Pieces used as they are (icons, a phone frame, a newspaper header) as separate PNGs with a transparent background, in the same box.
- Colors: the current palette is in `common/ui_style.gd` (INK `#14282B`, PAPER `#F5F1E8`, CARD `#FBF9F3`, TEAL `#2F7F79`, CORAL `#E4694F`, and tints). A new palette can replace it there in one place.

**Refreshing the screenshots:** after a screen changes, run `tools/capture_screens.tscn` in Godot (open it, press F6). It plays the story with shortcuts in an off-screen 1920 × 1080 view, saves each screen to `mockups/current/<id>.webp`, and rebuilds `mockups/asset_exchange.html` from `tools/asset_exchange_template.html` (edit the template, not the output). It calls `main.gd`'s internals, so a change to the story flow may need a change there too.

`mockups/` has a `.gdignore`, so Godot does not import or export the mockups.
