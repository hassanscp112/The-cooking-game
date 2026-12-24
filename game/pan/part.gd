extends RefCounted
## Frying: a wide iron pan on its own little bowl of coals, and all that happens in it. See core/plugs.gd

var title := "Frying"
var node := "res://pan/frying.gd"
var cards := {
	frypan = {model = "Pan", file = "res://pan/pan.glb", mass = 1.6, sound = "iron",
		solid = [{wall = [[0.098, 0.0058], [0.114, 0.0085], [0.127, 0.0150], [0.138, 0.0250], [0.151, 0.0480]], thick = 0.006, floor = 0.0055},
			{bar = Vector3(0, 0.026, 0.150), to = Vector3(0, 0.0585, 0.232), r = 0.009}, {bar = Vector3(0, 0.0590, 0.240), to = Vector3(0, 0.0808, 0.384), r = 0.0135}],
		grips = [{bar = Vector3(0, 0.0785, 0.368), to = Vector3(0, 0.0640, 0.272), r = 0.0135, back = Vector3(1, -0.2, 0), diag = 52.0}]},
}
