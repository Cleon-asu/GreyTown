# Grey Town: multiplayer plan and status

**Last updated:** 2026-12-05 (MP0 to MP5 done; hidden while solo gets the new story)
**Branch:** `feature/multiplayer`
**Parent plan:** [plan.md](plan.md) (solo mode remains the source of truth for world, models, interiors and cases)
**Transport:** `addons/tube` (WebRTC P2P, session codes, no dedicated server)
**Target:** fast-paced 1v1 online play via itch.io (desktop browser), plus LAN/local testing where supported

Status legend: `todo` · `in progress` · `done` · `blocked (why)`

---

## 1. Status at a glance

| # | Milestone | Status |
|---|---|---|
| MP0 | Tube setup & 4.7.2 smoke test: enable plugin, `TubeContext`, trackers + STUN/TURN, ping RPC test | **done** (desktop, with the `webrtc_native` GDExtension; TURN fetch moved to MP6) |
| MP1 | `Net` autoload & Lobby UI: Host/Join 5-char code, copy button, role swap, Quick/Full toggle, disconnect handling | **done** |
| MP2 | Match loop & cameras: `MatchDirector`, Panic meter, fast-paced start, Vex god-view + Peek Inside, win screens & Rematch | **done** |
| MP3 | Cat-and-mouse stealth: Spy hidden from Vex while walking; 3s signal ping on magnifier, pickup or door use | **done** |
| MP4 | Vex abilities 1 & 2: Fake Drop (dynamic decoy + Board "Flag Fake" counterplay) and Signal Jam (beacon + lens static) | **done** |
| MP5 | Vex abilities 3 & 4: Curfew / Crowd Surge (door lock + panic slow) and Bot Flood (Board spam pop-ups) | **done** |
| MP6 | Web export & real-network test on itch.io (two browsers + strict Wi-Fi / TURN) + Solo regression check | todo (blocked: web export templates and the Web preset; Solo regression on desktop **done**) |
| MP7 | Balance & polish: Spin costs, Panic rates, audio cues, first-time Vex tooltips | todo |
| MP8 | Adapt to the new story: the new case files (no board links in them), the phone, the closed Town Hall and hotel, the rebuilt rooms; then bring the title button back | todo (multiplayer is hidden until then) |

---

## 2. Decisions

| Date | Decision |
|---|---|
| 2026-12-05 | **Mode: Asymmetric 1v1 cat-and-mouse — The Spy vs. Minister Vex.** Player 1 investigates and restores color; Player 2 plays Minister Vex from an isometric god-view, casting disinformation tactics to stall and drive town panic to 100%. |
| 2026-12-05 | **Fast-paced matches (~3–5 min).** Skip the long opening cutscene and tip-card pauses. Default to **Quick** (2 random phases from 1–4 + dash to *The Daily Tide*), with **Full** (all 4 cases + finale) selectable in the lobby. |
| 2026-12-05 | **Online first (itch.io via Tube) + browser-tab testing.** Web builds use native browser WebRTC (5-char room code). Testing uses the Web export template in two browser tabs (no `webrtc-native` desktop GDExtension needed). |
| 2026-12-05 | **Commit `addons/tube/` on this branch.** Un-ignored via `addons/*` + `!addons/tube/` in `.gitignore` so teammates get Tube automatically while `addons/godot_ai/` stays ignored. |
| 2026-12-05 | **Host is always network authority, regardless of role.** Peer 1 owns match state (Panic, Spin, cooldowns, win/loss) whether Host plays Spy or Vex. Swapping roles between rematches never drops or migrates the session. |
| 2026-12-05 | **Simplicity & main-mode alignment first.** Zero duplicated scenes, buildings, models or case JSONs. Multiplayer attaches through narrow, guarded hooks so Solo stays identical and future `.glb` / item / case updates on `main` work automatically in both modes. |
| 2026-12-05 | **Desktop testing uses `webrtc_native`.** The GDExtension sits in `addons/webrtc_native/` (git-ignored, each developer installs it). Two desktop instances on one PC connect through Tube with real room codes. Browser-tab testing waits for the web export templates (MP6). |
| 2026-12-05 | **Debug-only ENet fallback.** In a debug build, room code `LOCAL` (type it, then Host or Join) opens an ENet room on `127.0.0.1:24680` instead of Tube. Release builds ignore it. |
| 2026-12-05 | **All RPCs live in `Net`; the director only listens to signals.** Rematch reuses `rpc_start_match` (the scene reloads on both peers, the room stays open). Every effect from the host goes through one `rpc_apply(kind, data)`: `cast`, `fake_taken`, `fake_gone`, `jam_gone`, `phase`. |
| 2026-12-05 | **In a match the Board shows only scraps the spy has found**, so a Fake Drop is indistinguishable until it is picked up. Picking up a fake gives the usual `-3%`; each fake still on the board when the case is solved adds `+10%`. |
| 2026-12-05 | **Curfew works on any enterable building,** not only the current lead. Clicking ground with Curfew armed casts Crowd Surge; NPCs within 18 m run to the point. |
| 2026-12-05 | **Bot Flood cards overlap the Board** (open question 1 answered with the default), capped at **6** on screen so a spamming Vex cannot bury it. |

---

## 3. Alignment guardrails (how we keep `main` and multiplayer in sync)

Because 3D models (`.glb`), props, interiors and case files will keep changing on `main`, multiplayer follows five strict rules:

1. **No scene or data forks.** Multiplayer runs directly on `island.tscn`, `interiors/*.tscn`, `art/materials/`, `ColorFX`, `GameState`, and `content/cases/phase*.json`. Never create `island_mp.tscn` or duplicate interiors.
2. **Program against stable contracts, never grey-box internals.**
   - *Buildings:* only call `building_id`, `get_door_point()`, `get_focus_point()`, `get_focus_zoom()`, `set_cutaway()`, `set_ghost()`. Never reference grey-box child meshes—when `Model` `.glb` nodes arrive, multiplayer works unchanged.
   - *Clues:* read active spots from the `"hidden_spots"` group (`scrap_id`, `phase`, `global_position`) and `GameState`. Never hardcode room coordinates or scrap IDs in multiplayer code.
   - *Navigation:* snap all Vex-placed effects (Fake Drop, Jammer Beacon, Crowd Surge) onto the live navigation mesh via `NavigationServer3D.map_get_closest_point(...)` so nothing clips into newly added furniture or models.
   - *Visuals:* reuse `ColorFX`, `island.set_alert()`, `island.set_crowd_mode()`, and `UIStyle` so both modes share one look and feel.
3. **Solo mode is a strict no-op path.** Every hook in existing scripts checks `Net.in_match`. When `false`, zero multiplayer logic runs and zero multiplayer UI is shown.
4. **Transport survives scene reloads.** `TubeClient` lives inside the `Net` autoload, not inside `main.tscn`, so `get_tree().reload_current_scene()` on rematch keeps both players connected.
5. **Keep it small and data-driven.** Only 4 Vex abilities, ~10 explicit RPCs, and Vex's fake-clue text lives in `content/multiplayer/vex_decoys.json` (same pattern as `content/cases/`).

---

## 4. Gameplay design: Spy vs. Minister Vex

### Core loop & win condition

- A shared **Town Panic** meter runs from **0% to 100%** (starts at **20%**).
- Panic creeps up slowly over time (~0.35%/s) so the Spy is always under pressure.
- **Spy wins** by solving the match's cases and reaching **The Daily Tide** (the bell tower, `B5_BellTower`, id `newspaper`) before Panic reaches 100%.
- **Minister Vex wins** if Panic reaches **100%** first.

| Event | Panic change | Other effect |
|---|---|---|
| Passive creep | `+0.35% / sec` | Constant match clock |
| Spy collects a real scrap | `-3%` | Emits 3s Signal Ping |
| Spy links a wrong pair on Board | `+6%` | Normal bounce + reason |
| Spy links a Vex Fake Drop on Board | `+10%` | Fake revealed & discarded |
| Spy **Flags Fake** correctly on Board | `-10%` | Fake destroyed; Vex Spin regen stunned for 6s |
| Spy **Flags Fake** on a *real* clue | `+5%` | Card shakes; clue stays |
| Spy disables a Vex Jammer Beacon | `-6%` | Beacon removed early |
| Spy solves a case | `-25%` | Phase color returns (`ColorFX`); advances to next lead immediately |

### Cat-and-mouse stealth (Signal Pings)

- **Vex always sees:** the full island (free WASD / drag pan + scroll zoom), the Panic & Spin bars, which phase is active, and which building the Spy is currently inside.
- **Spy stays hidden while walking:** Vex does **not** see the Spy's mesh during normal movement.
- **Spy reveals a Signal Ping (3s)** whenever they:
  - Hold the magnifier (pings every 2.5s while held),
  - Collect a scrap, or
  - Open / exit a building door.
- During a ping, the Spy and a pulsing ring appear at their position on Vex's screen—giving Vex a window to predict, jam, or plant traps, while rewarding the Spy for brief, deliberate scans.
- **Peek Inside:** When the Spy enters a building, Vex gets a one-click **Peek Inside** toggle (or `Tab`) that snaps Vex's camera to the dollhouse interior at `INTERIOR_ORIGIN` (the same room loaded locally on Vex's client) so Vex can cast abilities indoors or jump back to the island to set up a Curfew at the door.

### Minister Vex's 4 abilities

Vex has a **Spin** resource (**0–100**, starts at **50**, regenerates **8/s**; paused for 6s when counter-flagged). Cast by pressing **1–4** (or clicking the ability button) and clicking the target.

| Key | Ability | Cost | Cooldown | Effect | Spy counterplay |
|---|---|---|---|---|---|
| **1** | **Fake Drop** | 35 | 10s | Click any walkable ground (island or current room) to plant a fake `HiddenSpot` using a phase-matched red herring from `vex_decoys.json`. Glows inside the Spy's magnifier like a real clue. Max 2 active at once. | Spot the bogus detail on the Board and click **Flag Fake** → `-10%` Panic and **6s Spin stun** on Vex. |
| **2** | **Signal Jam** | 30 | 12s | Click to drop a pulsing **Jammer Beacon** (lasts 12s, radius 7 m). While the Spy is inside its radius, their magnifier shrinks and shows static noise (`jam` shader uniform). | Walk up and click the Jammer to smash it early (`-6%` Panic), or search outside its radius. |
| **3** | **Curfew / Surge** | 40 | 14s | Click an **enterable building** to lock its door for **8s** (visual tape/ring + siren flash), OR click **ground** to surge panicking NPCs toward that point (slows Spy walk speed by 40% for 4s if caught within 4 m). | Gather outdoor clues during a Curfew, or route around the crowd surge. |
| **4** | **Bot Flood** | 25 | 12s | Instant cast: adds `+4%` Panic and injects **3 noisy bot pop-up cards** onto the Spy's Evidence Board (queued if the Board is currently closed, appearing the next time they open it). | Rapidly click `×` on the bot cards to clear them (~1.5s). |

### Pacing & endings

- **Fast start:** After both players click Ready (or Host clicks Start), show a 2-second role banner (*"SPY: Expose the truth before Panic hits 100%"* / *"MINISTER VEX: Drive Panic to 100% before they publish"*) and begin immediately with the town grey and siren on.
- **Quick vs. Full:**
  - **Quick (default):** Host shuffles `[1, 2, 3, 4]` and picks **2 random phases** → then *The Daily Tide* dash. Target length: **3 minutes**.
  - **Full:** Phases 1 → 2 → 3 → 4 → *The Daily Tide*. Target length: **5–6 minutes**.
- **Between phases:** No tip-card wait. Solving a case fades in that phase's color over 1.5s, drops Panic by 25%, and immediately unlocks the next lead.
- **Match end:**
  - *Spy wins:* Shows *The Daily Tide* front page (`BOTS PAID FOR BY MINISTER VEX`) + match summary (time, fakes caught, peak panic).
  - *Vex wins:* Shows an alternate front page (`GREY TOWN VOTES VEX — TRUTH NEVER REACHED PRESS`) + match summary.
  - Both screens offer **Rematch**, **Swap Roles & Rematch**, and **Leave Room** without dropping the Tube connection.

---

## 5. Architecture

### New files (cleanly isolated)

```
res://
  content/multiplayer/
    vex_decoys.json                   Phase-themed fake scraps for Fake Drop + bot spam lines for Bot Flood
  mechanics/autoload/
    net.gd                            Autoload "Net": owns TubeClient, TURN fetch, Host/Join/Leave, role state
  mechanics/multiplayer/
    tube_context.tres                 TubeContext: 15-char app_id, readable code charset, WSS trackers, STUN
    match_director.gd                 Child of Main (dormant in Solo): Panic, Spin, pings, 4 abilities, RPCs
    dev_bot.gd                        Debug only ("--mp-bot"): plays this player's side so one person can test both
  ui/multiplayer/
    lobby.gd                          Host/Join room code overlay, role swap, Quick/Full toggle, status/errors
    vex_hud.gd                        Vex HUD: Panic & Spin bars, 4 ability slots, Peek Inside toggle, ping badge
    board.gd                          The evidence board (multiplayer only since the new story)
  ui/common/
    meter.gd                          Labeled bar used for Panic (both players) and Spin (Vex)
```

### Minimal hooks in existing files

| Existing file | Change (all guarded by `Net.in_match`) | Impact on Solo |
|---|---|---|
| `project.godot` | Enable `addons/tube/plugin.cfg`; add `Net` autoload | None |
| `mechanics/main.tscn` | Add `MatchDirector` (child of Main), `UI/VexHud` and `UI/Lobby` (both hidden) | None |
| `mechanics/actors/npc.gd` | Add `surge(point, seconds)`: run to the point, then walk back | Never called in Solo |
| `mechanics/actors/spy.tscn` | `path_desired_distance` 0.5 → 1.0 (fixes the spy stalling on the beach; a Solo bug too) | Fix applies to both |
| `.gitignore` | `addons/*` + `!addons/tube/` so teammates receive Tube. Since the team folders: `webrtc_native` is committed too (desktop libraries only); `godot_ai` stays ignored | None |
| `ui/story/story.gd` | Add `"Multiplayer (1v1)"` button on title; add Vex-win front page & rematch buttons | One extra button on title |
| `mechanics/main.gd` | ~5 narrow hooks: route Vex camera/clicks to `MatchDirector`; check building Curfew in `_use_door()`; include Vex decoys in `_update_magnifier()` & Jammer beacons in `_click()`; notify `MatchDirector` on pings/pickups/door/solve; fast start & fast case advance | Zero behavior change |
| `mechanics/autoload/game_state.gd` | Add `add_runtime_scrap(data)`, `remove_runtime_scrap(id)`, `is_fake(id)`, `board_scraps()`, `found_count()` (runtime scraps cleared in `reset()` / `start_phase()`); `try_link` returns `"fake"` with the decoy's tell | Zero behavior change |
| `ui/multiplayer/board.gd` | In multiplayer only: add **Flag Fake** button/right-click on cards + render Bot Flood spam overlays | Hidden in Solo |
| `ui/hud/hud.gd` | Add compact top Panic bar (shown only when `Net.in_match`) | Hidden in Solo |
| `art/shaders/magnifier_lens.gdshader` | Add `uniform float jam = 0.0;` (static grain & lens shrink when `> 0`) | `0.0` default = no-op |

### RPC contract (host-authoritative, 9 RPCs, all in `Net`)

All gameplay rules are validated on **Peer 1 (Host)** so state can never diverge. Requests from the client are checked against the sender's role (`_sender_is`). When the host plays the Spy or Vex, its own requests run locally through the same path.

| RPC | Direction | Reliability | Payload |
|---|---|---|---|
| `rpc_lobby_state` | Host → Peer | reliable | `{host_role, quick}` |
| `rpc_start_match` | Host → All (also rematch) | reliable | `{phases: Array[int], seed, host_role, quick}`; reloads the scene on both |
| `rpc_match_tick` | Host → All | unreliable ordered (2 Hz) | `{panic, spin, stun, cd: Array[float]}` |
| `rpc_spy_ping` | Spy → Vex | reliable | `{pos: Vector3, where: String, reason: "magnifier"\|"pickup"\|"door"}` |
| `rpc_spy_interior` | Spy → Vex | reliable | `where: String` (building id, `""` = outdoors) |
| `rpc_spy_event` | Spy → Host | reliable | `type: "collect"\|"link_bad"\|"link_fake"\|"flag_ok"\|"flag_bad"\|"jam_clear"\|"solve"\|"finale"`, `data` |
| `rpc_vex_cast` | Vex → Host | reliable | `{ability: int, pos: Vector3, where: String, target: String}` |
| `rpc_apply` | Host → All | reliable | `kind: "cast"\|"fake_taken"\|"fake_gone"\|"jam_gone"\|"phase"`, `data` (a cast carries its id, decoy text or bot lines) |
| `rpc_match_over` | Host → All | reliable | `winner: "spy"\|"vex"`, `stats: {time, peak, fakes, solved, panic}` |

*(Notice: no per-frame 60 Hz physics/transform syncing! Because the Spy is hidden between Signal Pings, bandwidth is tiny and WebRTC jitter barely affects game feel.)*

---

## 6. Tube transport & feasibility notes

### Online on itch.io (Web / HTML5)

- **Native WebRTC:** HTML5 exports use the browser's built-in WebRTC stack—no GDExtension needed for players.
- **Room code:** Use an unambiguous 5-character set on `TubeContext.session_id_characters_set`:
  `ABCDEFGHJKLMNPQRSTUVWXYZ23456789` (uppercase + digits, excluding `0/O/1/I`). Auto-uppercase input on Join.
- **Multiple trackers:** Configure several `wss://` trackers from `addons/tube/README.md` (`tracker.androodev.com`, `tracker.openwebtorrent.com`, `tracker.files.fm:7073/announce`, `tracker.btorrent.xyz`, `tracker.ghostchu-services.top:443/announce`) so a single offline tracker does not block sessions.
- **STUN + TURN fallback:** Configure Google & Cloudflare STUN servers, plus fetch ephemeral TURN credentials on session start (e.g., via `https://api.androodev.com/turn` as documented in `addons/tube/README.md`, with graceful fallback if unavailable) so players behind symmetric NAT or venue/campus Wi-Fi can still connect.
- **Web export checklist:** When creating the Web preset (M9 in `docs/plan.md`), set **Filters to export non-resource files** to include both `content/cases/*.json` and `content/multiplayer/*.json`.

### Local multiplayer & dev testing

| Scenario | Feasibility | How it works |
|---|---|---|
| **2 browsers on same Wi-Fi (itch.io)** | Works out of the box | Web cannot use UDP LAN broadcast, so Tube signals via WSS tracker, then WebRTC ICE upgrades to a direct local LAN path automatically. |
| **2 desktop builds on same Wi-Fi** | Works with `webrtc_native` | Tube runs local UDP signaling automatically—works even without internet. |
| **2 editor/desktop instances on 1 PC** | **Verified** with `webrtc_native` | The GDExtension is in `addons/webrtc_native/` (git-ignored; without it desktop fails silently). Tested: editor hosts, a second instance joins by code. |
| **Dev fallback** | **Built** (debug only) | Room code `LOCAL` uses `ENetMultiplayerPeer` on `127.0.0.1:24680`, with no Tube or internet needed. |

### Testing both roles alone (debug builds)

Command-line flags go after `--` (user args). They do nothing in release builds.

| Flag | Effect |
|---|---|
| `--mp-host` | Open a room on start (prints `[Net] Room code: XXXXX`) |
| `--enet` | With `--mp-host`: use the `LOCAL` ENet room instead of Tube |
| `--mp-join=CODE` | Join a room on start (`--mp-join=LOCAL` for ENet) |
| `--mp-role=vex` | Host plays Vex (default: Spy) |
| `--mp-full` | Full match (all 4 phases) instead of Quick |
| `--mp-autostart` | Host starts the match 1 s after player 2 arrives |
| `--mp-autorematch` | Host rematches 6 s after a match ends |
| `--mp-bot` | `dev_bot.gd` plays this player's side (Vex casts at the last ping; Spy collects, flags fakes, solves and runs to the newspaper) |

Typical run: start a second instance with the Godot console exe, `--path <project> -- --mp-host --enet --mp-autostart --mp-bot`, then in the editor's running game open Multiplayer, type `LOCAL` and press Join, and play the other role by hand. For a real Tube room, drop `--enet` and join with the printed code.

### Disconnect & edge-case hygiene

- Call `tube_client.refuse_new_connections = true` once 2 players are connected (1v1 lock).
- Listen to `peer_unstabilized` / `peer_stabilized` to show a small `"Reconnecting..."` pill instead of kicking immediately.
- On `peer_disconnected` or `session_left`, cleanly tear down `MatchDirector`, reset `GameState`, and return to the Lobby/Title with a clear one-line message.
- **Built:** the room locks at 2 players (extra peers are kicked); `peer_unstabilized` shows "Connection unstable. Reconnecting..."; a disconnect mid-match reloads to the title with "The other player left the room." / "The host closed the room." (tested by killing the host mid-match).
- **Not built yet (MP6):** fetching ephemeral TURN credentials. Only STUN is configured, so strict NATs may fail to connect.

---

## 7. Implementation order

1. **MP0 (15–30 min):** Enable `tube`, create `mechanics/multiplayer/tube_context.tres`, verify `webrtc-native` (or browser build) with a tiny Host/Join + ping RPC test in Godot 4.7.2. Catch any engine/WebRTC compatibility issues *before* building gameplay.
2. **MP1:** Build `mechanics/autoload/net.gd` and `ui/multiplayer/lobby.gd`; wire the `"Multiplayer (1v1)"` button on `story.gd`.
3. **MP2:** Build `mechanics/multiplayer/match_director.gd` and `ui/multiplayer/vex_hud.gd` (shell: Panic bar, Spin bar, Vex free-pan camera + Peek Inside, fast-paced Spy flow, end screens & Rematch).
4. **MP3:** Add Spy stealth + 3s Signal Pings (magnifier, pickup, door). Playtest the core tension even before spells!
5. **MP4:** Add `content/multiplayer/vex_decoys.json`, **Fake Drop** + Board **Flag Fake**, and **Signal Jam** + `magnifier_lens.gdshader` `jam` effect.
6. **MP5:** Add **Curfew / Crowd Surge** and **Bot Flood** (Board spam pop-ups).
7. **MP6:** Export Web build to itch.io, test across two machines/networks, and verify Solo mode plays identically from Title to Finale.
8. **MP7:** Playtest balance (Panic creep, Spin regen, cooldowns, Quick match length) and add audio/visual polish.

---

## 8. Open questions

Questions 1–3 are answered (see section 2):
- `addons/tube/` is un-ignored in `.gitignore` and committed on `feature/multiplayer`.
- Testing workflow: two desktop instances with `webrtc_native` (or the `LOCAL` ENet room) until the web export templates are installed; then two browser tabs for MP6.
- Quick mode picks **2 random phases** out of phases 1–4.

- Bot Flood cards overlap the Board until dismissed (the default), capped at 6.

Still open (using sensible defaults until changed):
1. **Balance (MP7):** In bot-vs-bot tests a Vex spamming Bot Flood (25 Spin, 12 s) pushes Panic up fast, while a perfect Spy finishes Quick in under a minute. Real playtests decide whether to raise Bot Flood's cost or lower its Panic, and whether Quick needs more scraps or a longer walk. *Default: keep the numbers in section 4.*

---

## 9. Log

- **2026-12-05:** Plan created on `feature/multiplayer`. Chosen mode: fast-paced asymmetric 1v1 cat-and-mouse (**The Spy vs. Minister Vex**) using `addons/tube`, aligned with `main` via zero-fork architecture and guarded hooks.
- **2026-12-05:** Confirmed decisions: un-ignore `addons/tube/` in `.gitignore`, test via Web export template (two browser tabs), Quick mode = 2 random phases from 1–4. Started MP0: enabled Tube in `project.godot`, created `mechanics/multiplayer/tube_context.tres` (5 WSS trackers + Google/Cloudflare STUN + unambiguous 5-char room code charset), verified clean load in Godot 4.7.2. Web export templates still need to be installed in Godot (`Editor > Manage Export Templates`) for two-tab WebRTC testing.
- **2026-12-05:** MP0 to MP5 done. Built `Net` (Tube + debug ENet room), the Lobby, `MatchDirector`, the Vex HUD, Signal Pings, all four abilities, Flag Fake and bot cards on the Board, the jam static in the lens, end screens with Rematch / Swap roles / Leave room. Tested with two instances on one PC: a real Tube room over `webrtc_native`, the `LOCAL` ENet room through the Lobby, both roles (Vex by hand and by bot, Spy by bot), every ability by key and by click, Peek Inside with the spy in the café, a Spy win (2 cases in 0:39) and a Vex win, Swap roles & rematch, Leave room, and killing the host mid-match. Solo regression: no Panic bar, no Flag buttons, "Scraps 1 / 4". No errors in the game log. Fixed along the way: the spy stalling on the beach (`path_desired_distance` 1.0, a Solo bug too). Next: MP6 needs the web export templates, a Web preset (with `content/cases/*.json` and `content/multiplayer/*.json` in the non-resource filter) and a TURN fetch.
- **2026-12-05:** The Spy's magnifier now opens the first-person close-up (see `docs/plan.md`). It is local to the Spy's screen: Signal Pings, the jam (smaller lens with static) and Vex's view work as before. Checked in a bot match.
- **2026-12-05:** Solo moved to a new story (see the S1 entry in [plan.md](plan.md)). **Multiplayer is hidden:** the title has no Multiplayer button (`story.gd` keeps the `multiplayer_pressed` signal and `main.gd` its hooks, so it still compiles and runs). It is not adapted yet (MP8): the board needs `links` that the new cases no longer have, the Spy uses the board, not the phone, Vex's decoys (`vex_decoys.json`) are about the old flood story, and some old spots (the alert phone, the crowd footage, the Town Hall and hotel rooms) are gone. The multiplayer scripts still load with the main scene without errors; a match was not run.
