# Art

- `materials/`: one material per palette color (`m_*.tres`). Every one uses `shaders/greyable.gdshader`.
- `shaders/`: `greyable` (grey to color), `greyable_fade` (fading walls when the spy enters), `magnifier_lens` (the lens overlay).
- `textures/`: small textures, if a material needs one.

## Grey to color

Each material has a `color_group`: 0 neutral, 1 blue, 2 yellow, 3 green, 4 red, 5 always in color. The town starts grey and each solved case brings one group back (blue, then yellow, green, red); neutral surfaces warm up with them. The spy and the UI markers are always in color. In the editor every material shows its full color.

| Group | Comes back after | On the island |
|---|---|---|
| Blue | Case 1, the fake account | Sea, blue roofs |
| Yellow | Case 2, the AI photo | Beach sand, lamp light |
| Green | Case 3, the bots | The forested hill, bushes |
| Red | Case 4, who paid | Terracotta roofs |
