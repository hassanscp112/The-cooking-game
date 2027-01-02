# One village, one king

The first small test of "kingdoms run by bots, and people with real lives". One village of about 40 to 55 people and one king, on a simple map. It is a web page, nothing of it is in the game. All names are placeholders, and there is no faith in it: both are Hassan's to decide.

Open `index.html` through any small web server (`python3 -m http.server`), or look at the published page.

## What is what
- `sim.js`: the rules. One step is one week. It knows nothing about the page.
- `land.js`: the ground: fields, roads, river, and where a building may stand.
- `words.js`: what people say, remember and look like, and the signs of what is coming.
- `map.js`: the pixel map, the hooded people and the small pictures.
- `page.js`, `index.html`, `style.css`, `fonts/`: the page.

## How it works
- **Every roll is fixed.** A roll is made from the number of the village, the kind of thing, the person and the week. So a village is only its number plus the list of what you did, and it always plays out the same. That makes "the world without it" possible: the same village is run again without one of your deeds.
- **Everything has a cause.** Each event names the events that caused it (`because`). The diary can walk back to why, and forward to what came of it. What came from the player is marked.
- **The king is a bot.** Every season he gives each choice a number (tax, soldiers, war, help, building, visiting), from his chest, his soldiers, his villages and his character, and takes the highest. He never cheats.
- **Houses are built in steps.** They need wood, straw, dry weather and hands, and stand unfinished when something is missing. What is lost stays lost.

## Tests
- `node test/check.js 1 8`: 150 years of eight villages with random deeds: nobody is in two places, no stock goes below zero, no unwanted word, and the same village comes out again.
- `node test/many.js 24 150`: do villages stay alive, and is it believable (hunger, ages, wars, tax)?
- `node test/deeds.js dry war tax`: what does a deed change after 2 and 10 years?
- `node --expose-gc test/cost.js 250 20`: time and memory for many villages at once.
- `node test/look.js OUTDIR`: opens the page like a person would and takes pictures. Needs Playwright.
- `node test/try.js 91 30 3`: prints the diary of one village.
