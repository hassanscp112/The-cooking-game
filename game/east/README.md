# What grows and is made in the far east

Hassan, 2027-01-01: "if a Chinese player starts playing and he knows how to make his traditional dish and he has the ingredients in the game, he can actually do it without me needing to intentionally add the meal to the game." On 2027-01-02, about the missing ingredients: "All of them, one group after another". This is the first group.

There is no dish in here and there must never be one. These are foods, each of them behaves as in life on every station, and what comes of them follows from the rules for all food (`cooking/`). `tests/world_play.gd` cooks some real dishes with them: `d_pho`, `d_mapo_tofu`, `d_rice_noodles`, `d_cabbage_fry`, `d_fried_tofu`, `d_red_beef`, `d_tofu_soup`, `d_cabbage_dumpling`, `d_cucumber_salad`, `d_ginger_fish`, `d_ginger_chicken`.

Not in the game: soy sauce (a real one holds a little alcohol: Hassan decides), rice wine, vinegar.

| Food | What it does |
|---|---|
| `ginger` | sharp raw, mild and fragrant cooked. Keeps its shape, browns at its edges, gives a pale gold to water. In the mortar it becomes a wet pulp |
| `cabbage` | a bunch of leaves that lie in one another: a slice is a flower of rings and falls apart into leaves. Wilts to a third, lets out much water, white ribs turn glassy, sweet when cooked |
| `tofu` | already done when it is bought, it only has to get warm. Stays white in a soup, drinks some of it, never falls apart. In hot oil it gets a golden skin. Breaks to crumbs in the mortar |
| `rice_noodles` | dry nests, stiff until water reaches them. Done in a third of the time of wheat noodles. From then on the same thing as the ones pulled by hand (`noodles/bundle.gd`), only white and flat |
| `star_anise` | wood: nobody chews it, it only gives. Two of them are enough for a pot, and colour it brown. Ground in the mortar it is a spice |
| `sesame_oil` | roasted, brown, strong: a spoonful at the end. It fries like all fats (`Brew.FATS`) |
| `sichuan_pepper` | a pinch out of its bowl, or ground. Sharp and fragrant |

## Where things are
- `part.gd` all of it: cards, how the knife goes through, crates, slate, colours in water, who brings them (`gifts` east_1 to east_3). How each cooks and tastes: `cooking/larder.gd`. Prices: `WARES` in `evening/worth.gd`.
- `stall.gd` brings the table `far` (`core/places.gd`) with the first of its crates and takes it away with the last. `_at(column, step)` says where a crate stands: five columns, three steps. Free are columns 1 to 4 on the middle step and the whole upper one, for the foods of other lands.
- `noodle_crate.gd` a crate of five real nests.
- `tools/art/east_foods.py` the four foods with their insides, `tools/art/east_jars.py` jug, bowl and nest, `tools/stations/far_stall.py` the stall.

## Traps
- White food is painted cooler than it is: every light here is a flame, and what is white on the sheet comes out tan.
- A kind in `same` of a part loses its own larder line, name and picture. Rice noodles are not "the same as noodles": they are in `Larder.NOODLES` and in `GROUPS.noodles` of `evening/orders.gd`.
- Who asks for oil by name asks `Brew.FATS`, or the next oil doesn't fry.
- No cut may show a cross: the star has seven arms, ginger never four knobs.

## Where the pictures come from
All CC0. The ginger is "Food Ginger 01" by Oliver Harries, Poly Haven, https://polyhaven.com/a/food_ginger_01, made smaller and closed. Cloth, straw, clay and wood are the scans the whole kitchen uses, see `tools/art`. Everything else is made by the scripts above.
