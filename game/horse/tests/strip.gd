extends Node3D
## How the horse moves, picture by picture and in numbers: OUT.png WHAT SECONDS_BEFORE SECONDS_BETWEEN PICTURES [TURN of the camera, degrees] [WIDE] [HIGH] [FAR]
## WHAT: walk, trot, turn (a curve), spot (turns where it stands), stop, stand, any mood in Horse.MOODS, and whatever Horse can do by its name (nod, shake, swish, paw ...)
var horse := Horse.new(3)
var cam := Camera3D.new()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Tests.plain(self, cam)
	add_child(horse)
	horse.dress()
	horse.set_process(false)
	horse.stand_at(Vector3.ZERO, 0.0)
	match a[1]:
		"walk":
			horse.walk([Vector3(0, 0, -30)])
		"trot":
			horse.pace = 2.3
			horse.walk([Vector3(0, 0, -60)])
		"turn":
			horse.walk([Vector3(0, 0, -2), Vector3(-2, 0, -4), Vector3(-5, 0, -4), Vector3(-8, 0, -1)])
		"spot":
			horse.walk([], PI * 0.8)
		"stop":
			horse.walk([Vector3(0, 0, -3)])
		_:
			if Horse.MOODS.has(a[1]):
				horse.feel(a[1], 99.0)
			elif horse.has_method(a[1]):
				horse.call(a[1])
	var from := float(a[2])
	var gap := float(a[3])
	var n := int(a[4])
	var side := deg_to_rad(float(a[5]) if a.size() > 5 else 90.0)
	var wide := int(a[6]) if a.size() > 6 else 4
	var high := float(a[7]) if a.size() > 7 else 0.98
	var far := float(a[8]) if a.size() > 8 else 4.3
	var nums := Tests.Numbers.new(horse)
	var t := 0.0
	var sheet: Image
	for i in n:
		while t < from + gap * i:
			horse.frame(1.0 / 60.0)
			nums.look()
			t += 1.0 / 60.0
		var at := horse.position + Vector3(0, high, 0)
		var y := horse.yaw + side
		cam.look_at_from_position(at + Vector3(-sin(y), 0.18, -cos(y)) * far, at)
		for k in 2:
			await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		if sheet == null:
			sheet = Image.create(im.get_width() * wide, im.get_height() * ceili(n / float(wide)), false, Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(i % wide * im.get_width(), i / wide * im.get_height()))
	sheet.save_png(a[0])
	print("HORSE ", nums.say())
	get_tree().quit()
