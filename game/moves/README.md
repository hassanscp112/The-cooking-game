# Players put things and stations where they like

Hassan: "make so that i can change place of stuff and stations".

Hold the button on a station's side for half a second: both hands lift it, with everything on it. You walk with it, the wheel (a second finger on a phone) turns it, a click sets it down. A chalk line shows where it will stand: pale is free, red is not. F, or the turning button on a phone, is one step of the wheel. Both hands go straight to its edge, wherever on it one looks: never into the embers first (`_edge` in `z_station.gd`, Hassan saw a hand in the middle of the fire). The same for ten pieces on the cart's own table; those go where you look. A click on a table never moves it. A piece that holds something, like the eggs or the jar of irons: a click takes one out, as if it could not be moved, and holding lifts the whole of it.

| File | What |
|---|---|
| `moves.gd` | the 18 stations on the ground, the two high tables and the tray's stand among them (`Moves.ALL`): lifting, posing, setting down, where one may stand, telling friends, saving |
| `haul.gd` | what both hands hold of a station. Nobody sees it. It is an `Item`, so being held, shown to friends and let go need nothing new |
| `on_cart.gd` | the pieces on the cart's table (`OnCart.ALL`): the same, and small things that make room, two pieces that change places, the nearest free place |
| `shift.gd` | what both hands hold of such a piece |
| `mark.gd` | the chalk line and the shadow, also under a board, a tray or a pot in the hand: `../input/laying.gd` |
| `../input/jobs/z_station.gd` | the hand's job. The last one in the list on purpose: whatever else there is to do comes first |

## Where a station may stand
On level ground, in nothing else, on nobody. Never behind or before the counter, round the camp fire, at the seats, on the travelers' way in (`Moves._free`). And never so that somebody is shut in: before it stands, a net of 20 cm squares is flooded, and every cook, every station's working place, the fire, the stream and the way out must still be reached (`_shut_off`). A station that isn't bought yet keeps a place: if something stands there, it gets the nearest free one.

The two high tables (`cutting`, `stoves`) take their pieces along: the second pot, the pan and the burger iron with their fires (`OnCart.table_goes`, `stands`, `in_the_air`). The tripod over the cooks' fire can't be moved: `Clearing.FIRE` is a fixed place for 23 files.

In a line of `Moves.ALL`: `holds` is how high the hands take it, `apart` half the distance between them if the shape's own edge won't do, `fire` how high its embers are.

On the cart's table nothing goes past z 0.39: there the travelers get their bowls. Set down over another piece the two change places if both fit; over something else the line jumps to the nearest free place, up to 30 cm away. Things up to 1.3 kg step aside, a tray with all its glasses, and belong to their new place from then on.

## What your part has to do
Usually nothing, if it asks `Places` each time and keeps no place of its own: `Places.at("oven")`, `Places.stand("back_right")`, `Places.on_table(...)`. Things that lie on a station, their homes, its crates, its table, its blocks and its cats' ways are moved for you. If a part remembers places in the world:

    station_takes(station) -> [Node3D]           nodes that go along: lamps, crates, a cloth
    station_moved(station, by: Transform3D)      it was set down: multiply what you remember by `by`
    station_lifted(station)                      it is about to come up
    station_reaches(station) -> [Vector2]        points that need room too, seen from it: a handle that swings out

For a piece on the cart's table:

    counter_pieces() -> {name: {at, round or half, off, high, body}}
    counter_piece_at(name, to)                   it stands there now, in every picture while it is carried
    counter_takes() -> [Node3D]                  what stands there without being a thing, and goes along if it is on a piece
    counter_moved(name, by)                      it was set down

An item that slides about in a vessel by its own rules says `carried()`, see `pan/frying.gd`.

### A new station
A line in `Moves.ALL` (only at the end: the numbers 39900 to 39949 follow its order) and its place in `core/places.gd`. `tests/stations_move.gd` then lifts, turns, carries and sets it down, and looks whether anything stayed behind; it also says what to write under `room`. A new piece on the table: its name at the end of `OnCart.ALL` (39950 to 39999), and `tests/counter_move.gd` does the same.

## Friends and the saved game
Whoever carries it moves it. The exact place is told before the hands let go. If a cook leaves the game while carrying, it stands where it stood before. A friend who joins late gets all places (`pack`), and the saved game keeps them (`keep`, `kept`): only what stands somewhere else than in a new game.

## Checks
    godot --headless --fixed-fps 60 res://tests/stations_move.tscn     # every station: up, round, walked, down; nobody shut in; saved; not bought yet
    godot --headless --fixed-fps 60 res://tests/counter_move.tscn      # every piece on the cart's table; making room, changing places, the nearest free place
    tests/stations_two.sh [stoves|cutting]                             # three players: a late one, and one who leaves with a station in their hands
    tests/counter_two.sh                                               # the same on the table

`_not_in_the_fire` in the first two looks at every station and piece from all sides and measures how deep the hands get into it on their way.

Not tested: a real phone, VR.
