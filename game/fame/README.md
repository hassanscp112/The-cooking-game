# Fame, and those who have walked very far

Hassan, 2027-01-01: "Add a fame bar or level. The more you cook and the more you serve people, the more fame you have. Eventually, you'll get special customers that are visually different and distinguishable. They will order special meals, and they might even give you the ingredients for this special meal."

## Fame (`fame.gd`)
Every meal somebody has eaten adds to it. It only grows: a burnt soup costs nothing.

| | |
|---|---|
| eaten | 1 |
| what they wanted, or delicious | 2 |
| both | 3 |
| one exact meal, every food in it right | 4 |
| on top: a dish nobody ever cooked here | 3 |
| on top: for somebody from far away, what they wanted and good | 10 |

`STEPS` says how much each level needs. A dozen meals make level 3. It counts in both modes and belongs to the cart, not to a player. One sees it on the slate, over the picture after every meal (`ui/fame_bar.gd`), and above all slips while the key for the orders is held. A cart from before there was fame gets it from its notebook (`from_book`).

## The five (`specials.gd`)
| from level | who | brings | wants |
|---|---|---|---|
| 3 | `dune`, the desert walker, blue head cloth | desert truffles | lamb, rice or eggs with them |
| 4 | `cliff`, the climber, yellow hood and ropes | wild honeycomb | lamb or quail in honey |
| 5 | `diver`, copper helmet, glass floats | red prawns | prawn soup, in garlic, with rice |
| 6 | `frost`, the ice walker, white fur, snowshoes | cloudberries | venison with them |
| 7 | `leaf`, the rainforest walker, a leaf for a hat | vanilla | pumpkin soup or rice with it |

- With a new level the new one comes soon (`SOON`), after that one of them every 13 meals, later every 8 (`GAP`). Never two at once, never the same twice in a row, never as the first guest of a day.
- The first meal of each needs nothing but a pot and what it brings (the prawn soup an onion), so it can be made on every cart. The others are only asked for where there is a pan, rice and so on.
- Whoever gets what they wanted pays `Worth.FAR` coins more and says it in words of their own (`yes`).
- On the slip they have a star and their own hood (`evening/paper.gd`, `hoods.png`).
- Their figures: `tools/travelers/far/`. Each has one strong colour nobody else on the road wears, and carries the tools of its place. Nobody has a face.

## The gift (`bundles.gd`)
It comes out of the bag tied up in a cloth of their colour, is put down beside the slip, and they untie it (`_offer` in `travelers/traveler.gd`). Then real things lie there, which everybody can take, cut and cook. One line says what it is. When they have paid they take the cloth along, if it is empty. Else it stays until it is.
- The host says what was in it, everybody else gets told. What lies on the cloth is for the cooks: no traveler eats it from there.
- If somebody turns back before they have untied it, it opens by itself after `LATE` seconds: their slip would ask for something nobody has.
- `LIES` says where things lie. What is rare lies near the cook, the big piece behind it.

## A new one
1. a figure in `tools/travelers/far/`, its name in `Figure.KINDS`
2. a food only it brings, see `rare/README.md`
3. its line in `ALL` in `specials.gd`, its places in `LIES`, its hood in `tools/art/fame.py`
4. `fame/tests/rules.tscn`, and its visit in `fame/tests/visit.gd`

## Checks
    godot --headless res://fame/tests/rules.tscn                                # levels, who comes when, all their meals: two seconds
    godot --headless --fixed-fps 60 res://fame/tests/visit.tscn -- _dune        # a whole visit. Also _cliff _diver _frost _leaf, and
    godot --headless --fixed-fps 60 res://fame/tests/visit.tscn -- _it_sends_them _nobody_unties _cloth_stays _late_friend_sees _stop_in_between
To look at one: `tests/play.tscn -- OUT "start; fame 60; far diver prawn_soup; bundle; shot there"`. `fame N` sets the points, `fame +N` adds some, `bundle open` waits until the gift lies open. `served bowl water=230 broth=70 red_prawn=12 onion=30 ~salt=2.3` makes the meal out of what lies there, `served tasted`, `served pays` and `served gone` wait.
