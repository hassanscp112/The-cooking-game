class_name Steps
extends RefCounted
## What is still to be done until the camp stands, or everything is packed: a small row of pictures at the top, one for each step, and a stamp when the last
## one is done. Any part of the kitchen can have some: it has steps(), and gives back a list of
##   {of = "camp", at = 10, mark = "stones", part = 0.4}
## of: which row it belongs to, see STAMPS; at: its place in there; mark: a picture in Marks; part: how far it is, 0..1.
## A row is drawn from the moment one of its steps is open until all of them are done. Of two open rows the first in STAMPS is shown. One that is done stays
## in the list with all its steps, or nobody would see that it is.

const STAMPS := {kitchen = "Kitchen open", road = "Ready to go", camp = "Camp ready", roof = "Roof is up"}

static var _open := ""                      # the row that was shown a moment ago


## {of, stamp, steps}, or {} if there is nothing to do
static func now(k: Kitchen) -> Dictionary:
	if not Journey.on:
		return {}
	var rows := {}
	for p: Node in k.who(&"steps"):
		for s: Dictionary in p.steps():
			if not rows.has(s.of):
				rows[s.of] = []
			rows[s.of].append(s)
	for of: String in rows:
		rows[of].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	var was := _open
	_open = ""
	if rows.has(was) and _done(rows[was]):                   # for one picture: that is when it gets its stamp
		return {of = was, stamp = STAMPS[was], steps = rows[was]}
	for of: String in STAMPS:
		if rows.has(of) and not _done(rows[of]):
			_open = of
			return {of = of, stamp = STAMPS[of], steps = rows[of]}
	return {}


## a row is there that isn't done yet: the guide waits until the camp stands
static func busy() -> bool:
	return Journey.on and _open != ""


static func _done(row: Array) -> bool:
	return row.all(func(s: Dictionary) -> bool: return s.part >= 1.0)
