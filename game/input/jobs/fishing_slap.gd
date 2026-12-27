extends HandJob
## A fish in your hand and a friend in reach: hold it up and swing it. The faster, the further they fly.
## Hold it still, and they can take it.

const REACH := 1.75

var _fish: Catch
var _to := 0.0                   # radians it has swung to the right
var _shown := 0.0
var _fast := 0.0
var _again := 0.0
var _look := Vector3.ZERO


func title() -> String:
	return "slap"


func motion() -> String:
	return "out"


func fits(held: Item, _hit: Dictionary) -> Item:
	_fish = held as Catch
	return _fish if _fish and f._friend(REACH) else null


func begin(_on: Item, _at: Vector3) -> void:
	_to = 0.0
	_shown = 0.0
	_fast = 0.0
	_again = 0.0
	_look = f._mate.head + Vector3.DOWN * 0.25 if f._mate else f.cook.head + f.cook.facing() * Vector3.FORWARD


func frame(dt: float, drag: Vector2) -> Transform3D:
	var c := f.cook
	_to = clampf(_to + drag.x * 3.4, -1.25, 1.25)
	var was := _shown
	_shown = lerpf(_shown, _to, 1.0 - exp(-24.0 * dt))
	_fast = lerpf(_fast, (_shown - was) / maxf(dt, 0.001), 1.0 - exp(-20.0 * dt))
	_again = maxf(0.0, _again - dt)
	var turn := c.facing() * Basis(Vector3.UP, -_shown)
	var p := c.head + turn * Vector3(0.0, -0.16, -0.62)
	if _again <= 0.0 and absf(_fast) > 3.2:
		for o: Cook in c.kitchen.cooks.values():
			var d := o.head - c.head
			if o == c or Vector2(d.x, d.z).length() > REACH:
				continue
			var off := absf(wrapf(atan2(-d.x, -d.z) - (c.yaw - _shown), -PI, PI))
			if off < 0.30:
				_again = 0.5
				var side := turn.x * signf(_fast)
				var hard := clampf(absf(_fast) * 0.45, 1.6, 4.6) * clampf(0.7 + _fish.mass * 0.15, 0.7, 1.3)
				c.kitchen.shove(o, Vector2(side.x, side.z) * hard)
				_fish.fishing.tell("slap", [_fish.id, o.peer])
				Sfx.buzz(35)
	return Transform3D(Basis(Vector3.UP, -_shown * 0.7) * f._turned(p, true), p)


func work_at() -> Vector3:
	return f.cook.head + (_look - f.cook.head).normalized() * 0.6


func near() -> float:
	return FishingRod.upright(f, work_at())
