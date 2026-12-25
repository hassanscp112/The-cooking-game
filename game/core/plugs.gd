class_name Plugs
## A new piece of the kitchen (tea, a grill ...) is a folder of its own with a file `part.gd` in it. Nothing in here or in the
## other folders has to be changed for it: every folder is asked for one. All in it is optional:
##
##   extends RefCounted
##   var title := "Tea"                      its node is called so, and it is the word in its messages
##   var node := "res://tea/tea.gd"          looks after itself, see PARTS in kitchen.gd for what it may have
##   var cards := {glass = {...}}            things one can pick up, see cards.gd
##   var foods := {lemon = {...}}            how they take the knife, see foods.gd
##   var shapes := {lemon = {...}}           made by tools/art/make_food.py together with the model
##   var drinks := {tea = {...}}             new liquids, see brew.gd
##   var sounds := "res://tea/sound/"        its own recordings, cut by tools/sound/cut.py ... part=tea, see sfx.gd
##   var crates := {potato = {...}}          what never runs out, see pantry/pantry.gd
##   var chalk := {potato = {...}}           its little picture on the slate, see pantry/slate.gd
##
## Motions of the hand are files in input/jobs/, they are found by themselves too: call them after your part, tea_pour.gd

static var _all: Array[RefCounted] = []
static var _asked := false
static var _done := false
static var _after: Array[Callable] = []


## Adds what the parts bring to somebody's own list, as soon as all of them are there. A part.gd that only names a place loads half
## the kitchen while the parts are still being collected: whoever asked right then would get the first few only
## over: what a part says counts more than what stands in the list already
static func add_to(list: Dictionary, what: String, over := false) -> void:
	if _asked and not _done:
		_after.append(add_to.bind(list, what, over))
	else:
		list.merge(lines(what), over)


static func all() -> Array[RefCounted]:
	if not _asked:
		_asked = true
		var dirs := Array(ResourceLoader.list_directory("res://"))
		dirs.sort()                                          # the same order for every player
		for d: String in dirs:
			var file := "res://" + d + "part.gd"
			if d.ends_with("/") and ResourceLoader.exists(file):
				_all.append(load(file).new())
		_done = true
		for c in _after:
			c.call()
		_after.clear()
	return _all


## all lines of one sort, from every part
static func lines(what: String) -> Dictionary:
	var out := {}
	for p in all():
		var some: Variant = p.get(what)
		if some is Dictionary:
			for k: String in some:
				if out.has(k):
					push_error("two parts both bring a \"%s\"" % k)
				out[k] = some[k]
	return out
