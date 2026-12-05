# Art

- `materials/`: one material per palette color (`m_*.tres`). Every one uses `shaders/greyable.gdshader`.
- `shaders/`: `greyable` (grey to color), `greyable_fade` (fading walls when the spy enters), `magnifier_lens` (the lens overlay).
  The lens ring and handle are in `magnifier_lens.gdshaderinc`, shared by `magnifier_lens` (in game) and `title_lens` (the big magnifying glass behind the title, grey inside).
- `textures/`: small textures, if a material needs one.

## Night look

The town is a night scene (from the `25_adrian` diorama): moonlight, fog, glow and a soft vignette (`world/island.tscn`, `ui` vignette in `mechanics/main.tscn`). Grey is a cool blue-grey (`grey_tint` in `greyable.gdshader`); the color state is a deeper, more colorful night palette. The rooms inside buildings keep a bright light: `Island.set_indoor()` swaps the environment while the spy is inside. Street lamps carry a light that is cool white while grey and warms with the yellow group (`mechanics/world/lamp_light.gd`). `Building` adds plinth and cornice bands, arched windows and a few lit windows to the grey box.

## Grey to color

Each material has a `color_group`: 0 neutral, 1 blue, 2 yellow, 3 green, 4 red, 5 always in color. The town starts grey and each solved case brings one group back (blue, then yellow, green, red); neutral surfaces warm up with them. The spy and the UI markers are always in color. In the editor every material shows its full color.

| Group | Comes back after | On the island |
|---|---|---|
| Blue | Case 1, the fake account | Sea, blue roofs |
| Yellow | Case 2, the AI photo | Beach sand, lamp light |
| Green | Case 3, the bots | The forest behind the island (`Forest` in `world/island.tscn`, cloud-like `ForestClump` meshes painted by `watercolor_forest.gdshader`), bushes |
| Red | Case 4, who paid | Terracotta roofs |

### Waves

A color group can come back (or go away) as a wave instead of everywhere at once: `ColorFX.reveal(group, origin, seconds)`, `ColorFX.reveal_all(origin, seconds)` and `ColorFX.drain(origin, seconds)`. The wave is a sphere in world space; every greyable shader works out per pixel whether the pixel is inside it (`greyable_restore_at` in `art/shaders/greyable.gdshaderinc`, also used by the watercolor building shader), so the change follows buildings, floors, props and people. Neutral surfaces take the average of the four groups at that spot. The leading edge has a soft, uneven, glowing rim; its width, glow and unevenness are `wave_edge`, `wave_rim` and `wave_roughness` on `ColorFX`. When a wave ends the groups hold their final value, and `ColorFX.set_all` or an instant `set_restored` cancels or finishes a running one. Debug builds: keys 1-4 bring a color back as a wave from the middle of the island, 0 does all four (or drains them).
