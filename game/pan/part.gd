extends RefCounted
## Frying: a wide iron pan on its own little bowl of coals, and all that happens in it. See core/plugs.gd

const FILE := "res://pan/pan.glb"
const PAINT := "res://pan/pan.png"

var title := "Frying"
var node := "res://pan/frying.gd"
var cards := {
	frypan = {model = "Pan", file = FILE, mass = 1.6, sound = "iron", pool = true, most = 260.0,
		solid = [{wall = [[0.098, 0.0058], [0.114, 0.0085], [0.127, 0.0150], [0.138, 0.0250], [0.151, 0.0480]], thick = 0.006, floor = 0.0055},
			{bar = Vector3(0, 0.026, 0.150), to = Vector3(0, 0.0585, 0.232), r = 0.009}, {bar = Vector3(0, 0.0590, 0.240), to = Vector3(0, 0.0808, 0.384), r = 0.0135}],
		grips = [{bar = Vector3(0, 0.0785, 0.368), to = Vector3(0, 0.0640, 0.272), r = 0.0135, back = Vector3(1, -0.2, 0), diag = 52.0}]},
	turner = {model = "Turner", file = FILE, paint = PAINT, mass = 0.35, sound = "iron", solid = [{box = Vector3(0, 0.0015, -0.002), half = Vector3(0.040, 0.0025, 0.045)},
			{bar = Vector3(0, 0.030, 0.070), to = Vector3(0, 0.106, 0.185), r = 0.006}, {bar = Vector3(0, 0.112, 0.200), to = Vector3(0, 0.140, 0.296), r = 0.0125}],
		grips = [{bar = Vector3(0, 0.133, 0.272), to = Vector3(0, 0.118, 0.215), r = 0.0125, back = Vector3(1, 0.1, 0), diag = 40.0}], carry = Vector3(4, 0, 0), lay = Vector3(25.5, 0, 0), points = 0.18,
		tray = Vector3(0.040, 0.003, 0.046)},
}
var drinks := {
	oil = {colour = Color(0.93, 0.72, 0.20), tint = 0.8, thick = 0.12, fat = 1.0, cloud = 0.12},
	dihn = {colour = Color(0.96, 0.78, 0.26), tint = 1.0, thick = 0.15, fat = 1.0, cloud = 0.25},      # clarified butter, melted
}
