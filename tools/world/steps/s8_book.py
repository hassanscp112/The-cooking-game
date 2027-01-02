"""The book of life: plants, animals and food of every biome in every family of life. Used by s8_life for life.json.

A family is the life of one real part of the Earth, real kinds only. Every realm of a world gets one family as its teacher, so that two continents that were long apart are as different as Africa and South America. A line is  trees | bushes | on the ground | animals | food.
Food: after ~ when nature gives it: p spring, s summer, a autumn, w winter, r after the rains, y always. The seasons are those of the land itself (south of the equator half a year later).
Rules of the game kept here: no pork and no wild pigs, nothing that is drunk as alcohol or smoked, no meat of hunters, reptiles or frogs; fish only with scales (and shrimps, which the game has). Living things are shown without faces."""

BOOK = {
'europe': {
  4: 'oak, beech, lime tree, hornbeam, ash, wild cherry | hazel, holly, hawthorn, blackthorn | bluebells, wild garlic, ferns, moss | red deer, roe deer, red squirrel, hedgehog, badger, robin, woodpecker, tawny owl | hazelnuts~a, beechnuts~a, blackberries~s, wild garlic~p, porcini~a, chanterelles~s, crab apples~a, wild cherries~s, trout~y, forest honey~s',
  5: 'silver fir, spruce, larch, stone pine | juniper, alpenrose, bilberry | ferns, moss, wood sorrel | chamois, red deer, brown bear, lynx, capercaillie, nutcracker | bilberries~s, raspberries~s, pine nuts~a, porcini~a, trout~y, fir honey~s, juniper berries~a',
  6: 'Scots pine, spruce, birch, aspen | bilberry, lingonberry, juniper | reindeer lichen, cottongrass, moss, twinflower | moose, reindeer, brown bear, beaver, hazel grouse, crane, great grey owl | bilberries~s, lingonberries~a, cloudberries~s, porcini~a, birch sap~p, pike~y, perch~y, salmon~a, honey~s',
  8: 'willow and poplar along the rivers, wild pear | dwarf almond, wild rose, steppe cherry | feather grass, wild tulips, iris, sage | saiga, wild horse, marmot, great bustard, steppe eagle, hare, lark | wild wheat~s, wild onions~p, rhubarb~p, steppe cherries~s, lamb~y, sheep milk~p, quail~a, steppe honey~s',
  9: 'willow, poplar, tamarisk | reeds, bulrushes | water lilies, sedges | water buffalo, pelican, heron, otter, flamingo, kingfisher, geese in winter | carp~y, barbel~p, buffalo milk and its cream~y, reed shoots~p, dates~a, duck~w',
  10: 'none | dwarf juniper, alpenrose, dwarf willow | edelweiss, gentian, crocus, sweet grass | ibex, chamois, marmot, golden eagle, ptarmigan, bearded vulture | mountain thyme~s, sorrel~s, caraway~s, sheep and goat milk~s, bilberries~s, trout~s',
  11: 'none | dwarf birch, dwarf willow, crowberry | cottongrass, moss, lichens, saxifrage | reindeer, musk ox, arctic fox, lemming, snowy owl, ptarmigan, geese in summer | cloudberries~s, crowberries~a, arctic char~s, mountain sorrel~s, reindeer~y, goose~s',
  12: 'olive, holm oak, cork oak, stone pine, carob, cypress | rosemary, lavender, rockrose, myrtle, caper | wild orchids, asphodel, thyme, anemones | mouflon, fallow deer, hoopoe, bee-eater, tortoise, partridge, goats | olives~a, figs~s, pomegranates~a, almonds~s, pistachios~a, capers~s, thyme~p, rosemary~y, pine nuts~a, artichokes~p, chickpeas~s, saffron~a, partridge~a, thyme honey~s',
  13: 'date palm, acacia, tamarisk, jujube | white broom, saltbush, caper | desert truffles, spring flowers after rain | oryx, gazelle, camel, fennec, sandgrouse, desert hare, bustard | dates~a, desert truffles~r, jujubes~a, camel milk~y, capers~s, barley~p, salt~y'},
'east asia': {
  1: 'evergreen oaks, camphor tree, fig trees, bamboo | tea, camellia, wild ginger | ferns, orchids, moss | golden monkey, muntjac, silver pheasant, pangolin, flying squirrel | tea~p, bamboo shoots~p, lychees~s, longans~s, star anise~a, ginger~a, taro~a, rice~a, grass carp~y, oranges~w',
  3: 'Yunnan pine, oaks | rhododendron, azalea | ferns, lilies | red panda, macaque, golden pheasant | pine nuts~a, matsutake~s, walnuts~a, tea~p, bamboo shoots~p, buckwheat~a',
  4: 'maple, beech, oak, cherry, katsura, magnolia, zelkova | azalea, camellia, hydrangea, dwarf bamboo | moss, ferns, lilies, autumn leaves | sika deer, macaque, serow, raccoon dog, green pheasant, giant salamander, crane | chestnuts~a, persimmons~a, shiitake~a, yuzu~w, walnuts~a, mountain herbs~p, bamboo shoots~p, tea~p, river trout~y',
  5: 'Korean pine, fir, Yezo spruce, larch | rhododendron, magnolia vine | ferns, moss, peonies | musk deer, takin, tiger, red panda, nuthatch | pine nuts~a, magnolia vine berries~a, matsutake~a, rhubarb~p, walnuts~a, trout~y',
  6: 'larch, dwarf stone pine, birch, poplar | honeyberry, wild rose, lingonberry | moss, reindeer lichen | moose, reindeer, brown bear, sable, musk deer, flying squirrel, capercaillie | pine nuts~a, honeyberries~s, lingonberries~a, rose hips~a, grayling~y, salmon~s, milk caps~a',
  8: 'elm, poplar, wild apricot | pea shrub, sea buckthorn | feather grass, edelweiss, wild leek | wild horse, Mongolian gazelle, marmot, demoiselle crane, eagle, two-humped camel | wild leek~s, sea buckthorn~a, apricots~s, lamb~y, sheep milk and dried curd~s, millet~a, buckwheat~a',
  9: 'willow, alder | reeds, wild rice | lotus, water chestnut | red-crowned crane, white stork, otter, mandarin duck, wild geese | lotus root~a, lotus seeds~a, water chestnuts~a, carp~y, duck~a, rice~a',
  10: 'none | dwarf rhododendron, cushion plants | blue poppies, gentian, edelweiss | yak, Tibetan antelope, wild ass, blue sheep, snow leopard, bar-headed goose, pika | highland barley~a, yak milk and butter~s, rhubarb~s, wild onions~s, turnips~a',
  13: 'saxaul, desert poplar, tamarisk | saltbush, goji | wild leek, desert grass | wild camel, goitered gazelle, wild ass, jerboa, saker falcon | melons~s, jujubes~a, goji berries~s, sea buckthorn~a, apricots~s, camel milk~y, salt~y'},
'south asia': {
  1: 'dipterocarp giants, fig trees, durian, wild mango, rattan palm | wild banana, ginger, tree ferns | orchids, pitcher plants, ferns, moss | orangutan, gibbon, hornbill, elephant, tapir, mouse deer, flying lemur | durian~s, mango~s, rambutan~s, jackfruit~s, mangosteen~s, coconut~y, black pepper~w, ginger~a, turmeric~w, cinnamon~r, sago~y, wild honey~p',
  2: 'teak, sal, flame tree, banyan, bamboo, sandalwood | curry leaf bush, jasmine | tall grass, dry leaves | spotted deer, langur, peafowl, tiger, elephant, gaur, sloth bear | mango~s, tamarind~w, jackfruit~s, curry leaves~y, moringa~p, amla~w, cardamom~a, wild honey~p, lentils~w',
  3: 'chir pine, grey oak, tree rhododendron | barberry, raspberry | ferns, lilies | goral, langur, black bear, pheasants | golden raspberries~p, bayberries~s, walnuts~a, tea~p, cardamom~a, fern tips~p',
  4: 'oak, horse chestnut, walnut, maple | rhododendron, viburnum | ferns, primroses | barking deer, langur, black bear, monal | walnuts~a, apples~a, morels~p, wild apricots~s, honey~s, trout~y',
  5: 'deodar, blue pine, fir | rhododendron, juniper | ferns, primroses | musk deer, tahr, red panda, monal | pine nuts~a, morels~p, walnuts~a, wild strawberries~s, trout~y',
  7: 'silk cotton tree, sal, acacia | jujube bushes | elephant grass | elephant, rhinoceros, swamp deer, gaur, peafowl, blackbuck | jujubes~w, tamarind~w, sesame~a, millet~a, pigeon peas~w, wild honey~p',
  9: 'silk cotton tree, screw palms | elephant grass, reeds | lotus, water lilies | rhinoceros, wild water buffalo, swamp deer, sarus crane, otter | rice~a, rohu carp~y, lotus seeds~a, water chestnuts~a, buffalo milk~y, duck~w',
  13: 'khejri tree, desert teak | ker bush, jujube | dune grass | blackbuck, chinkara gazelle, camel, great bustard, desert fox | ker berries~p, khejri pods~s, jujubes~w, pearl millet~a, moth beans~a, cluster beans~a, camel milk~y',
  14: 'stilt mangroves, mangrove apple, nipa palm | sea holly, mangrove ferns | air roots, mud | spotted deer, tiger, proboscis monkey, kingfisher, mudskipper, fiddler crab | shrimps~y, mullet~y, barramundi~r, mangrove honey~p, palm sugar~w, coconut~y'},
'africa': {
  1: 'mahogany, kapok, ebony, oil palm, iroko | coffee, raffia palm | giant ferns, arrowroot, orchids | gorilla, chimpanzee, okapi, forest elephant, bongo, grey parrot, hornbill | coffee~a, palm fruit~y, yams~a, melegueta pepper~a, plantain~y, okra~s, wild honey~w, tilapia~y',
  2: 'baobab, tamarind, miombo trees | wild custard apple | dry grass, wild hibiscus | sable antelope, kudu, elephant, bushbaby, guinea fowl | baobab fruit~w, tamarind~w, wild hibiscus~a, mushrooms of the miombo~r, wild honey~p, guinea fowl~y',
  3: 'yellowwood, juniper, wild olive | giant heather | ferns, moss | colobus monkey, bushbuck, turaco | wild honey~p, coffee~a, wild blackberries~s, cardamom~a',
  4: 'yellowwood, stinkwood, wild olive | tree ferns, wild currant | ferns, arum lilies | bushbuck, blue duiker, turaco, vervet monkey | wild plums~s, honey~s, wild currants~s, mushrooms~r',
  7: 'umbrella acacia, baobab, marula, sausage tree, shea | whistling thorn, aloe | red oat grass, star grass, termite hills | wildebeest, zebra, giraffe, elephant, lion, impala, ostrich, secretary bird, guinea fowl | sorghum~a, millet~a, okra~r, cowpeas~a, baobab fruit~w, tamarind~w, shea nuts~s, watermelon~r, guinea fowl~y, ostrich eggs~s, tilapia~y, wild honey~p',
  8: 'karee, sweet thorn | wild rosemary bushes | red grass, star lilies | springbok, blesbok, black wildebeest, blue crane, meerkat | sorghum~a, wild onions~p, lamb~y, wild asparagus~p, guinea fowl~y',
  9: 'sycamore fig, palms, fever tree | papyrus, reeds | water lilies, floating grass | lechwe, kob, hippo, shoebill, crowned crane, fish eagle, sitatunga | tilapia~y, Nile perch~y, African rice~a, water lily roots~w, palm nuts~y, duck~w',
  10: 'juniper, tree heather | giant lobelia, torch lilies | tussock grass, everlasting flowers | gelada, walia ibex, mountain nyala, red highland wolf, bearded vulture | teff~a, barley~a, enset~y, lentils~w, highland honey~a, coffee~a',
  12: 'silver tree, wild olive | protea, heaths, rooibos, honeybush | bulbs that flower after rain, pelargonium | bontebok, sugarbird, penguin, tortoise, Cape mountain zebra | rooibos~s, honeybush~a, sour figs~s, wild garlic~p, fynbos honey~p, sea bream~y, almonds~s',
  13: 'camel thorn, quiver tree, doum palm | nara bush, welwitschia | stone plants, desert flowers after rain | gemsbok, springbok, meerkat, ostrich, sociable weaver, addax | nara melons~s, tsamma melons~a, dates~a, Kalahari truffles~r, marama beans~a, ostrich eggs~s, salt~y',
  14: 'red mangrove, white mangrove | raffia palm | air roots, mud | flamingo, pelican, mudskipper, manatee, kingfisher | shrimps~y, mullet~y, tilapia~y, coconut~y, palm fruit~y'},
'north america': {
  1: 'mahogany, ceiba, breadnut, sapodilla | cacao, allspice | bromeliads, orchids, ferns | howler monkey, toucan, tapir, quetzal, jaguar, ocellated turkey | cacao~a, vanilla~w, avocado~s, allspice~s, papaya~y, breadnuts~s, sapote~p, wild turkey~y',
  2: 'kapok, gumbo limbo, guanacaste tree, tree morning glory | organ pipe cactus, acacia | bromeliads | coati, magpie jay, macaw, white-tailed deer, jaguar | prickly pears~s, plums of the mombin~s, corn~a, chili~a, squash~a, tamarind pods~w, wild honey~p',
  3: 'Montezuma pine, oaks, oyamel fir, strawberry tree | manzanita, dahlia, sage | pine needles, ferns | monarch butterflies in winter, thick-billed parrot, white-tailed deer, trogon, coati | corn~a, beans~a, chili~a, avocado~s, squash~a, pine nuts~a, boletes~s, oregano~s, wild turkey~y',
  4: 'sugar maple, red oak, hickory, tulip tree, beech, tupelo | blueberry, spicebush, mountain laurel | ferns, trillium, wild leek | white-tailed deer, black bear, raccoon, chipmunk, wild turkey, blue jay, beaver | maple syrup~p, blueberries~s, cranberries~a, pecans~a, hickory nuts~a, wild leeks~p, pawpaw~a, squash~a, wild turkey~a, trout~y',
  5: 'redwood, Douglas fir, Sitka spruce, red cedar, ponderosa pine | huckleberry, salmonberry, salal | sword ferns, moss, sorrel | elk, black bear, bald eagle, mountain goat, blue jay of the west, beaver | salmon~a, huckleberries~s, salmonberries~p, camas bulbs~p, morels~p, chanterelles~a, pine nuts~a, trout~y, elk~a',
  6: 'white spruce, black spruce, larch, paper birch, jack pine | blueberry, Labrador tea, highbush cranberry | moss, lichen, bunchberry | moose, caribou, black bear, lynx, beaver, loon, snowshoe hare | blueberries~s, cranberries~a, wild rice~a, birch syrup~p, walleye~y, lake trout~y, morels~p',
  8: 'cottonwood, bur oak | sagebrush, wild rose, chokecherry | big bluestem, buffalo grass, coneflowers, sunflowers | bison, pronghorn, prairie dog, burrowing owl, prairie chicken, coyote | sunflower seeds~a, bison~a, saskatoon berries~s, prairie turnips~s, corn~a, beans~a, squash~a, wild onions~p, sage~s, wild plums~s',
  9: 'bald cypress, cabbage palm | sawgrass, wax myrtle | water lilies, duckweed | alligator, roseate spoonbill, egret, otter, manatee, wood stork | bass~y, hearts of palm~y, wild rice~a, duck~w, muscadines~a, mayhaws~p',
  10: 'none | dwarf willow, mountain heath | forget-me-nots of the heights, lupines, moss campion | bighorn, mountain goat, pika, marmot, ptarmigan, grizzly | huckleberries~a, wild onions~s, glacier lilies~s, trout~s, whitebark pine nuts~a',
  11: 'none | dwarf birch, dwarf willow, Labrador tea | cottongrass, lichens, mountain avens | caribou, musk ox, arctic fox, polar bear, snow goose, snowy owl, ground squirrel | arctic char~s, cloudberries~s, crowberries~a, caribou~a, goose~s, ptarmigan~w',
  12: 'live oak, grey pine, bay laurel | manzanita, sage, mountain lilac | golden poppies, lupines | mule deer, condor, California quail, roadrunner, jackrabbit | acorns~a, pine nuts~a, manzanita berries~s, sage~y, walnuts~a, miner\'s lettuce~p, quail~a, sage honey~s',
  13: 'saguaro, mesquite, palo verde, tree yucca | creosote, ocotillo, prickly pear, sagebrush | flowers after rain | desert bighorn, roadrunner, kit fox, desert tortoise, jackrabbit, hummingbird | prickly pears~s, saguaro fruit~s, mesquite pods~s, tepary beans~a, chili~a, chia~p, pine nuts~a, mesquite honey~p',
  14: 'red mangrove, black mangrove, buttonwood | sea grape | air roots, mud | pelican, roseate spoonbill, manatee, frigatebird | shrimps~y, snapper~y, mullet~a, sea grapes~a, mangrove honey~s, coconut~y'},
'south america': {
  1: 'Brazil nut tree, kapok, rubber tree, palms, mahogany | cacao, heliconia | bromeliads, orchids, giant water lilies | jaguar, sloth, macaw, toucan, howler monkey, tapir, capybara, tree frogs | cacao~p, Brazil nuts~w, acai~s, cassava~y, pineapple~s, papaya~y, guava~a, vanilla~w, cashew~s, arapaima~y',
  2: 'bottle tree, umbu, quebracho, carob tree | cactus, thorn bushes | bromeliads, dry leaves | armadillo, seriema, parakeets, marmoset, brocket deer | umbu fruit~r, cashew~s, peanuts~a, sweet potatoes~a, beans~a, corn~a, carob pods~s, guava~a, wild honey~p',
  3: 'alder, mountain cedar, walnut | tree tomato, fuchsia | ferns, bromeliads | spectacled bear, brocket deer, guan, hummingbirds | tree tomatoes~a, cherimoya~a, beans~a, walnuts~a, chili~a',
  4: 'southern beech, monkey puzzle, ulmo, myrtle | fuchsia, calafate, giant rhubarb | ferns, moss, bamboo | pudu, huemul, black woodpecker, puma, hummingbird | monkey puzzle nuts~a, ulmo honey~s, wild strawberries~s, murta berries~a, calafate berries~s, potatoes~a, giant rhubarb~p, morels~p',
  5: 'alerce, monkey puzzle, Andes cypress | calafate, fuchsia | ferns, moss | pudu, huemul, puma, condor, black woodpecker | monkey puzzle nuts~a, calafate berries~s, wild strawberries~s, morels~p, potatoes~a',
  7: 'pequi, buriti palm, trumpet trees | guavira, cashew bush | golden grass, termite hills | maned wolf, giant anteater, rhea, armadillo, pampas deer, toucan | pequi~s, baru nuts~a, cashew~a, cassava~y, guavira~p, buriti fruit~w, peanuts~a, corn~a, hearts of palm~y',
  8: 'ombu, calden | calafate, saltbush | pampas grass, tussocks | guanaco, rhea, mara, pampas deer, burrowing owl, condor | beef~y, lamb~y, potatoes~a, calafate berries~s, wild mint~s, rhea eggs~p, prickly pears~s',
  9: 'palms, trumpet trees | water hyacinth, reeds | giant water lilies | capybara, marsh deer, jabiru, caiman, giant otter, hyacinth macaw, scarlet ibis | pacu~y, dorado~y, wild rice~a, cassava~y, duck~w, palm nuts~y',
  10: 'paper-bark tree | tola, tall puya | ichu grass, green cushion plants | vicuna, llama, alpaca, flamingo, condor, mountain viscacha | potatoes~a, quinoa~a, oca~a, maca~a, lupin beans~a, Andean mint~s, alpaca~y, chia~a',
  11: 'dwarf southern beech | crowberry, calafate | moss cushions, tussocks | guanaco, upland goose, penguin, condor, red fox | red crowberries~s, calafate berries~s, wild celery~s, goose~s',
  12: 'soapbark tree, boldo, Chilean palm | hawthorn acacia, tall puya | bulbs, lilies | degu, grey fox, tinamou, giant hummingbird, condor | palm nuts~a, boldo leaves~y, peumo berries~a, wild strawberries~s, pepper berries~a, avocado~w, tomatoes~s',
  13: 'tamarugo, column cactus | saltbush | flowers after rare rain | guanaco, vicuna, flamingo, grey fox, hummingbird | cactus fruit~s, carob pods~s, quinoa~a, corn~a, chanar fruit~s, sea bass~y, salt~y',
  14: 'red mangrove, black mangrove, acai palm | heliconia | air roots, mud | scarlet ibis, capuchin monkey, kingfisher, manatee | shrimps~y, mullet~a, snook~y, acai~s, coconut~y'},
'australia': {
  1: 'hoop pine, fig trees, red cedar, tree ferns | cordyline, lilly pilly | ferns, orchids | cassowary, tree kangaroo, birds with long plumes, cockatoo, flying fox | macadamia~a, finger limes~a, lilly pilly~s, taro~y, sago~y, breadfruit~s, bananas~y, sugar cane~w, ginger~w, barramundi~r',
  2: 'bottle tree, eucalyptus | wattle, emu bush | dry grass | pademelon, brush turkey, cockatoo | wattle seed~s, bush nuts~s, native limes~s, wild honey~p',
  3: 'hoop pine, southern beech | rhododendron | ferns, moss | tree kangaroo, long-plumed birds, cuscus | sweet potatoes~y, sugar cane~y, taro~y, screw-pine nuts~s, highland greens~y',
  4: 'giant eucalyptus, southern beech, tree ferns | waratah, tea tree | ferns, moss | koala, wombat, lyrebird, kookaburra, platypus, wallaby | mountain pepper~a, wattle seed~s, leatherwood honey~s, native raspberries~s, yam daisy~p, macadamia~a',
  5: 'pencil pine, King Billy pine, snow gum | tea tree, mountain pepper | moss, ferns | wombat, wallaby, platypus, currawong | mountain pepper~a, leatherwood honey~s, native raspberries~s, snow berries~a',
  7: 'boab, white gum, woollybutt eucalyptus, screw palm | grevillea, wattle | spear grass, termite hills | kangaroo, wallaby, emu, frilled lizard, brolga, cockatoos | billygoat plums~a, boab fruit~w, bush tomatoes~w, yams~w, bush honey~p, magpie goose~w, barramundi~r',
  8: 'river red gum, weeping myall | saltbush, wattle | Mitchell grass, kangaroo grass | kangaroo, emu, galah, echidna, budgerigar | wattle seed~s, quandongs~p, saltbush~y, yam daisy~p, emu eggs~w, lamb~y',
  9: 'paperbark, river red gum | reeds | lotus, water lilies | magpie goose, brolga, pelican, black swan, crocodile | wild rice~a, lily bulbs~w, barramundi~r, magpie goose~w, lotus seeds~a',
  10: 'snow gum | alpine mint bush | snow grass, billy buttons | wombat, echidna, gang-gang cockatoo, pygmy possum | mountain pepper~a, snow berries~a, alpine honey~s',
  12: 'jarrah, karri, banksia, grass tree | heath, wattle | everlasting daisies, kangaroo paw | quokka, numbat, black cockatoo, emu, honey possum | quandongs~p, wattle seed~s, jarrah honey~s, bush yams~w, saltbush~y, sandalwood nuts~s, sea bream~y',
  13: 'mulga, desert oak, white gum | saltbush, emu bush | spinifex, desert pea | red kangaroo, emu, bilby, budgerigar, wedge-tailed eagle | bush tomatoes~s, quandongs~p, wattle seed~s, desert limes~s, desert figs~s, bush onions~r, emu eggs~w',
  14: 'grey mangrove, stilt mangroves | mangrove palm | air roots, mud | crocodile, mudskipper, flying fox, black-necked stork | barramundi~r, mullet~a, shrimps~y, mangrove honey~s'},
'lonely islands': {
  1: 'tree ferns, ebony, traveller\'s palm, koa | vanilla, hibiscus | orchids, moss | lemurs, chameleons, honeycreepers, fruit bats, birds that forgot to fly | vanilla~w, breadfruit~s, taro~y, coconut~y, bananas~y, candlenuts~a, wild pepper~s, sea bream~y',
  2: 'fat baobabs, flame tree | octopus trees | dry leaves, aloes | ring-tailed lemur, tortoise, ground birds | baobab fruit~w, tamarind~w, wild honey~p, cape peas~w, sea bream~y',
  3: 'island pine, tree heath | broom | pine needles | blue finch, woodpecker, lizards | pine honey~s, chestnuts~a, mushrooms~a, goat milk~y',
  4: 'kauri, southern beech, tree ferns, red-flowering rata | flax, tree fuchsia | ferns, moss | kiwi, kea parrot, flightless parrot, bell bird, fantail | sweet potatoes~a, manuka honey~s, fern shoots~p, tree tomatoes~a, wild celery~s, sea bream~y',
  5: 'mountain totara, southern beech | tree daisies | moss, ferns | kea parrot, rock wren, kiwi | manuka honey~s, snow berries~a, fern shoots~p',
  7: 'palms, tamarind, dry coral tree | hibiscus | golden grass | lemurs, island hawk, goats, guinea fowl | tamarind~w, coconut~y, sweet potatoes~a, guinea fowl~y, sea bream~y',
  8: 'cabbage tree | flax, daisy bush | tussock grass | flightless rail, falcon, skinks | sweet potatoes~a, lamb~y, wild celery~s',
  10: 'none | tree daisies, silver swords | tussock grass, cushion plants | kea parrot, island goose | snow berries~a, wild spinach~s',
  12: 'dragon tree, island date palm, laurel, island pine | spurge, sage | wild lavender | blue finch, giant lizards, canary, goats | dates~a, palm honey~p, figs~s, almonds~w, goat milk~y, barley~p, prickly pears~s',
  13: 'dragon\'s blood tree, desert rose bottle tree, cucumber tree, frankincense tree | aloe, island pomegranate | flowers after the monsoon | island sunbird, white vulture, goats, cormorant | wild pomegranates~a, dates~s, tamarind~w, island honey~p, goat~y, sea bream~y, frankincense resin~w',
  14: 'grey mangrove, stilt mangroves | sea hibiscus | air roots | herons, mudskipper | mullet~y, shrimps~y, coconut~y'},
}
# What a family is asked when it has no line of its own for a biome: first the nearest in kind, then who else
LIKE = {1: (1, 3, 2), 2: (2, 7), 3: (3, 5, 4), 4: (4, 5), 5: (5, 4, 6), 6: (6, 5), 7: (7, 2), 8: (8, 7), 9: (9,), 10: (10, 11), 11: (11, 10), 12: (12, 8), 13: (13, 8), 14: (14, 1)}
COUSINS = {'europe': ('east asia', 'north america', 'africa'), 'east asia': ('europe', 'south asia', 'north america'), 'south asia': ('east asia', 'europe', 'africa'), 'africa': ('south asia', 'europe', 'lonely islands'), 'north america': ('europe', 'south america', 'east asia'), 'south america': ('north america', 'australia', 'africa'), 'australia': ('lonely islands', 'south america', 'south asia'), 'lonely islands': ('africa', 'australia', 'south asia')}
WHEN = dict(p='spring', s='summer', a='autumn', w='winter', r='after the rains', y='all year')
# Of what biomes the real parts of the Earth are made (share of their land, Ecoregions 2017); a realm takes the family whose home is most like it
HOME = {'europe': {4: .16, 5: .03, 6: .2, 8: .12, 12: .06, 13: .33, 11: .07, 10: .03}, 'east asia': {4: .3, 5: .08, 6: .1, 8: .15, 10: .2, 13: .15, 9: .02}, 'south asia': {1: .62, 2: .18, 13: .12, 14: .02, 3: .02, 5: .02, 7: .02},
        'africa': {1: .17, 7: .63, 13: .12, 10: .04, 9: .03, 14: .01}, 'north america': {6: .25, 11: .2, 4: .15, 5: .1, 8: .15, 13: .11, 3: .03, 12: .01}, 'south america': {1: .46, 7: .21, 2: .09, 8: .08, 10: .04, 13: .05, 4: .02, 9: .02},
        'australia': {13: .38, 7: .23, 1: .13, 8: .08, 12: .09, 4: .07, 2: .02}}


# Real parts of the Earth that hung together once, or for long had a bridge, and share old kinds since: marsupials and southern beeches, elephants and hornbills, maples and deer, camels and llamas
KIN = (('australia', 'south america'), ('north america', 'east asia'), ('africa', 'south asia'), ('north america', 'south america'), ('south asia', 'australia'), ('europe', 'north america'), ('africa', 'south america'), ('south asia', 'east asia'), ('europe', 'east asia'), ('europe', 'africa'))


def teachers(areas, lands, share=None):
    """areas: {realm: {biome: km2}}. Who teaches whom: {realm: family}. The realm with most green forest (kind 1, the first land of the game) is taught by Europe; small realms by the lonely islands, but cold ones by the land they share most with (ice wiped them clean); else the best fit of all together, nobody twice: when there are more continents than families, the rest are mixtures of two (KIN)."""
    import numpy as np
    from scipy.optimize import linear_sum_assignment
    total = {r: sum(a.values()) for r, a in areas.items()}; live = {r: sum(v for b, v in a.items() if b != 15) for r, a in areas.items()}
    out = {r: 'lonely islands' for r in areas if live[r] < 1.2e6}; out.update({r: 'nobody' for r in areas if live[r] < .05 * total[r]}); rest = [r for r in areas if r not in out]; names = list(HOME)
    like = lambda r, n: sum(min(areas[r].get(b, 0) / live[r], s) for b, s in HOME[n].items())
    if rest and max(lands.get(r, 0) for r in rest) > 0: first = max(rest, key=lambda r: lands.get(r, 0)); out[first] = 'europe'; rest.remove(first); names.remove('europe')
    if rest:
        i, j = linear_sum_assignment(np.array([[-like(r, n) for n in names] for r in rest]))
        for a, b in zip(i, j): out[rest[a]] = names[b]
        rest = [r for k, r in enumerate(rest) if k not in set(i)]
    mixed = [' and '.join(p) for p in KIN]                                                  # more continents than families: the others were once joined to two and keep half of each, no two continents are alike
    while rest:
        i, j = linear_sum_assignment(np.array([[-sum(like(r, n) for n in m.split(' and ')) for m in mixed] for r in rest]))
        for a, b in zip(i, j): out[rest[a]] = mixed[b]
        rest = [r for k, r in enumerate(rest) if k not in set(i)]
    for r in [r for r in out if out[r] == 'lonely islands' and share is not None and r <= len(share)]:
        big = [x for x in out if out[x] not in ('lonely islands', 'nobody') and x <= len(share)]
        if big and sum(areas[r].get(b, 0) for b in (6, 11)) > .7 * live[r]: out[r] = out[max(big, key=lambda x: share[r - 1][x - 1])]
    return out


def page(family, biome):
    """What lives there: {trees, bushes, ground, animals, food: [{what, when}], from}"""
    if ' and ' in family:                                                                  # every second kind of the one and of the other
        a, b = (page(f, biome) for f in family.split(' and '))
        if not a or not b or a['of'] == b['of']: return a or b
        have = {x['what'] for x in a['food'][::2]}; return {k: (f"{a[k]} and {b[k]}" if k == 'of' else a[k][::2] + [x for x in b[k][1::2] if x not in a[k][::2] and not (k == 'food' and x['what'] in have)]) for k in a}
    for b in LIKE.get(biome, ()):
        for f in (family,) + COUSINS.get(family, ()):
            if b == biome or f == family:
                if b in BOOK[f]:
                    t = [[x.strip() for x in part.split(',') if x.strip() and x.strip() != 'none'] for part in BOOK[f][b].split('|')]
                    return dict(trees=t[0], bushes=t[1], ground=t[2], animals=t[3], food=[dict(what=x.split('~')[0], when=WHEN[x.split('~')[1]]) for x in t[4]], of=f + ('' if b == biome else f', {BIOMES_[b]}'))
    return None


from world import BIOMES as BIOMES_
