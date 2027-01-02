extends RefCounted
## What the camp still has, and where more comes from. See stock.gd and README.md
var title := "Stock"
var node := "res://stock/stock.gd"
var cards := {
	# what buns are sold in: emptied into their crate
	bun_basket = {called = "Buns", own = "res://dolma/thing.gd", model = "Flat_Basket", file = "res://dolma/kit.glb", paint = "res://dolma/kit.png", scale = 1.16, mass = 0.35, sound = "wicker", two = true,
		solid = [{wall = [[0.120, 0.012], [0.142, 0.030], [0.156, 0.066]], thick = 0.010, floor = 0.012}], grips = [{rim = 0.160, y = 0.050}]},
}
