extends RefCounted
## What the camp still has, and where more comes from. See stock.gd and README.md
var title := "Stock"
var node := "res://stock/stock.gd"
const BASKET := {own = "res://dolma/thing.gd", model = "Flat_Basket", file = "res://dolma/kit.glb", paint = "res://dolma/kit.png", scale = 1.16, mass = 0.35, sound = "wicker", two = true,
		solid = [{wall = [[0.120, 0.012], [0.142, 0.030], [0.156, 0.066]], thick = 0.010, floor = 0.012}], grips = [{rim = 0.160, y = 0.050}]}

var cards := {
	# what buns are sold in, and all that a station hands out piece by piece: emptied where that belongs. What one sees in them: HEAPS in market/filled.gd
	bun_basket = BASKET.merged({called = "Buns"}),
	dolma_basket = BASKET.merged({called = "Dolma basket"}),
	pizza_basket = BASKET.merged({called = "Cheese and toppings"}),
	bread_basket = BASKET.merged({called = "Flatbreads"}),
}
