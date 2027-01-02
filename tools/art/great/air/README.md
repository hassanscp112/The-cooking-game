# The air of the great wood

Sun, moon, sky, clouds, mist, rain, wind and the light that all of it lets through: `game/great/air/`. Made files: `game/assets/great/air/`.

## The rules
- **By day the air is clear.** In the wood two thirds of a trunk are haze only after 260 m. What shows depth is light and shade, not milk.
- **Mist is something special.** It lies in the hollows and over the brook, 1 to 5 m high, from midnight until two hours after sunrise, and only after a night with little cloud, hardly any wind and damp air: about a third of the mornings of August to October. Thick beams belong to it.
- **A clear calm morning has a thin light** (`dawn`): a little haze and faint beams everywhere until about eight, no white.
- **The evening glows, it isn't foggy.** The air lights up round the low sun (`wood_glow` in `air_to`), elsewhere one sees far.
- **Never darker than this**, mean of a picture from 0 to 255 at the twenty random spots: day 75 to 120, 18:30 85, 19:00 72, 20:00 53, 22:00 51, rain and grey days 80. The night must not be brighter than the dusk.
- **Spots of sun belong under leaves.** Where the overview says open sky, here and on the sun's way down (12 and 20 m towards it, longer in low sun), `sun_through` gives full sun, and only real trees throw shade.
- No cross: sun, moon and stars have no rays of their own, and beams fade before they meet in the sun. The moon is plain. Rings of rain are arcs: a whole ring with a dark middle is an eye. Steam lies low and wide: upright it is a ghost.

## How it works
- `air.gd` (`ForestAir`, a Node3D): `LIGHT` has nine rows, one for each height of the sun, in them every colour. In between it mixes. `reckon(t)` reads the weather of an hour from `year.json`, `_soak` remembers what fell (wet ground, drops, steam), `show_hour()` hands everything over as global shader numbers `wood_*`.
- `light.gdshaderinc` is read by every paint of the forest: `sun_through` (spots of sun through the roof), `clouded` (shade of clouds), `from_sky`, `air_to` (air in the wood, mist), `far_to` (air over the crowns for miles), `wetted`, `autumn`, `gust_at`.
- `sky.gdshader`: sky, sun, moon, stars, heaps, veils, and behind the last tree a painted wall of more wood. `beams` only runs while there is mist or a thin morning light, `rain`, `fall` (leaves) and `steam` only when there is some: nothing to pay for otherwise.
- Ears: brook, leaves, rain on the crowns, drops, wind. All real recordings with CC0 (`sound.py` has the sources). No thunder yet: none was found with that licence, so lightning is only a weak far glow.

## To put it over another land
    var air := ForestAir.new()
    add_child(air)
    air.over(overview, Vector3(x, z, wide), ground, open, hollows)   # overview: {spot, high_map, gaps}; ground(p), open(p) -> float; hollows: the mist's floor, n x n metres, or nothing
    air.tell(material)                                                # once for every paint that reads light.gdshaderinc
    air.day = 232; air.hour = 18.2; air.settle()                      # settle() after every leap in time, or the ground keeps the wet of another day
    air.see(camera)                                                   # every picture
`clear_eye` goes to 1 by itself where there is no roof within 22 m: then the far air takes over. New `wood_*` numbers need a line in `[shader_globals]` of `game/project.godot`.

## To make it again
    python3 tools/art/great/air/sky.py                                # sky.png
    python3 tools/art/great/air/year.py .../weather-at-the-camp.json  # year.json
    python3 tools/art/great/air/sound.py                              # the sounds

## To look at it
As the floor does (`tools/art/great/floor/README.md`), with `day N` before the hour. Good days: 232 (21 August) clear with morning mist, 230 sun and heaps, 218 grey, 233 fog, 264 rain and wind, 275 thunderstorm, 290 wet October, 293 sunny October.

## Traps
- `weigh` can't weigh the beams on a machine without a graphics card, it swings by more than they cost. Count their steps instead: 6, and up to 16 within 20 degrees of the sun, a quarter more at worst.
- Lit shaders give their air as `FOG`, and the engine turns light into picture values before it. Unshaded ones and those with `fog_disabled` write picture values: `shown()`.
- The land is a small planet: from a hill of 100 m it ends after 4 to 5 km. Haze for 30 km would not be seen at all.
- The weather table has nights of rain below zero in August. `reckon` keeps them at 2.5 C.
- A far wood in haze under a dark sky looks like horror. Keep the rim of the sky lighter than the crowns.

## Not yet
Snow on the ground and on boughs. Thunder. Leaves that gather on the ground in October.
