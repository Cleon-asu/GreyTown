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

## For the UI designer

1. Draw each screen at **1920 × 1080** (the game's base size; it scales down to fit the window).
2. Export a PNG per screen and state into `mockups/`, named `<screen>_<state>.png`, for example `phone_case-file.png`, `phone_post.png`, `news_front-page.png`, `hud_inside.png`.
3. Images that appear in the game as they are (icons, a phone frame, a newspaper header) go in as separate PNGs: `<screen>/images/<name>.png`, with a transparent background.
4. Colors: the current palette is in `common/ui_style.gd` (INK `#14282B`, PAPER `#F5F1E8`, CARD `#FBF9F3`, TEAL `#2F7F79`, CORAL `#E4694F`, and tints). A new palette can replace it there in one place.
5. A programmer then builds the mockup in the screen's code.
