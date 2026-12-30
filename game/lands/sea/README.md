# The sea, shared by every land that has one

y = 0 is the sea. It lies towards -x (the sun sets over it) and its swell comes from there.

## What a land does for it
1. **Builder**: `import sea`, then `sea.lay(land, far, near, high=1.7, long=62., comes=-9.)` with the two tables of heights (what lies under 0 is the bed). It writes
   `sea_near.bin` and `sea_far.bin`: how deep, metres to the shoreline, how much later the swell arrives than over open water (it bends round headlands, slows down in shallows),
   how much of it is left (0 behind a reef, in a narrow bay). `still_near`, `still_far`: tables of 0 to 1 that calm it by hand. Give it the ground as it is **under the water**, not the upper edge of a cliff.
2. **Look**: a paint called `sea`: `{shader = "res://lands/sea/sea.gdshader", high = 1.7, long_ = 62.0, comes = Vector2(0.988, -0.156), deep = ..., shoal = ...}`. Every word is explained where the uniforms
   stand in `sheet.gdshaderinc`.
   - `sea.gdshader`: one sees through it where it is shallow (`clear`, `shoals`), it writes no depth and gets no ink. Ink lines of what stands under it do show through. For a warm lagoon.
   - `thick.gdshader`: a dark sea, drawn like land. Its crests get ink, what lies under it is hidden, and it costs less. For a cold sea.
3. **Script**: `sea = Sea.new(land)`, `add_child(sea)` in the land's own script.

## What everything else may ask
- Shaders: `#include "res://lands/sea/sea.gdshaderinc"` and `sea.feed(material)` once. Then `shore_at(p)` (deep, metres to the shoreline, late, how much is left), `swell_at(p, shore, bend, fine)` (height, steepness
  along x and z), `since_crest(p, shore)` (0 a crest is here, up to 1 until the next), `sets(dot(p, comes) + shore.z)` (big and small ones).
- Scripts: `sea.height(Vector2(x, z), seconds from now)`, `sea.shore(p)`, `sea.sets(along, time)`. `sea.high = 3.2` makes a storm, `sea.speed` slows its time.
- A beach that draws its own wash sets `ends = 0.0` in its paint: no sheet where the ground is higher than that. The usual -3.0 lets it run up under rocks.

## Cost
8 draws and about 22,000 triangles at most, all of them near the eye. It lies in 8 pieces, four round the eye (120 m) and four further out: what lies behind one's back is not drawn, nor a piece
in whose square there is no open sea (deeper than the paint's `ends`). A land with little sea can say `cells` (48 across each ring), `finest` (1.25 m) and `rings` (6) in its paint "sea"; `cells = 32` is less than half of it.

## Traps
- Something that rides on the swell must sample `shore_at` at the same place, or it slides through the waves.
- Where the swell from two sides of a rock meets, crests don't fit: `sea.lay` calms such seams.
- Nothing about the sea is in the hours: a neighbour's look without it could not blend.
