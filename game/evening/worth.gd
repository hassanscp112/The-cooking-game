class_name Worth
## Every number of the evening in one place: what a meal pays, what things cost, how many come. Change them here and nowhere else.

## coins for one dish that is what they asked for and delicious. Only how it was made counts, see "what" in cooking/dish.gd
const PRICE := {tea = 3, soup = 5, bread = 5, cold = 5, noodles = 6, fried = 6, kebab = 8, rice = 8, dolma = 8, masgouf = 9, roast = 9, pizza = 10}
const USUAL := 5                          # and for what nobody has written down yet
const NEW_DISH := 3                       # extra, the first time somebody loves a dish

## travelers a day and at the fire at once, for one, two, three and four cooks
const A_DAY := [6, 8, 10, 12]
const AT_ONCE := [2, 3, 4, 5]
## share of the day's travelers who come between these hours; in the morning it is quiet
const COME := [[9.5, 16.0, 0.34], [16.0, 21.4, 0.66]]
const FIRST_DAY := 7.6                    # but on the very first day somebody comes soon, so that there is something to do

## from which day on a slip may hold so many wishes at once
const TWO_FROM := 4
const THREE_FROM := 9
const NOD_OFF := 240.0                    # seconds somebody sits there hungry before the head sinks

## salt in grams for 100 g of food, as agreed for all food (cooking/)
const SALT := {bland = 0.4, right = 0.6, much = 1.2, too_much = 1.6}
const RAW := 0.25                         # more than this share still hard
const BURNT := 0.10                       # or black
const MUSH := 0.60                        # or fallen to pieces
const MUDDY := 0.6                        # tastes that fight each other
const LOUD := 2.4                         # one taste that shouts everything else down
const COLD := 38.0                        # degrees
const HOT := 82.0
const FEW := 60.0                         # grams: that was a spoonful, not a meal

## what the words on the slips mean, measured on the soups one can cook (evening/tests/probe.gd); a bowl holds 800 grams
const THICK := [0.40, 1.0]                # two loaves in a pot
const THIN := [0.0, 0.16]
const CLEAR := [0.0, 0.52]                # few things in much water
const BRIM := [560.0, 99999.0]
const SMALL_BOWL := [0.0, 260.0]
const BIG_PIECE := [3.0, 99.0]            # centimetres
const SMALL_PIECE := [0.0, 1.8]
const SOFT_PIECE := [0.0, 2.5]
const WARM := [42.0, 200.0]               # degrees
const STEAMING := [62.0, 200.0]
const LUKEWARM := [38.0, 60.0]
const MILD := [0.0, 0.9]                  # grams of salt in 100


static func price(what: String) -> int:
	return PRICE.get(what, USUAL)


static func cooks(n: int, table: Array) -> int:
	return table[clampi(n, 1, table.size()) - 1]
