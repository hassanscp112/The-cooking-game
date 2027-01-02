class_name Globe
## Where things are on a world that is 300 km round, and where the engine's own (0, 0, 0) lies on it.
## A place on the map is two numbers with double precision (GDScript's own float), x from 0 to ROUND and then from 0 again, z from north to south. The engine, the
## graphics card and physics only count with single precision, good to a hair near their zero and only to 1.5 cm at 150 km. So their zero comes along with whoever plays:
## once they are FAR from it, everything is put back by whole steps in one frame. What friends tell each other are places on the map, never the engine's.

const ROUND := 300000.0
const STEP := 256.0                                          # the zero only moves by this much, which single precision holds without a rest
const NOISE := "rHE0y/YXmljXkUApeq4Vo+sDk7Uyng7oK0Sv8segYho1ksM+Arp6j8+mPNol9YVY8Ue7YCatONxgh5wzW2rTAybiVH0/aytJBexfnwjbWC1wPuEbg05tkHq+ajaPAvysf9Ig+U+YN9xkBMaRrkQIpNcXnDP5bAWl6gzxzx+V8oRh/pwJw7LyeLuGIOLIOoP5z51c9NGtIsv7CR3Xg0LhUZoLXnbNa/IORYLubVHidCE8icd64s6XRLUpU3+uEcc+jbsc1ogh3qIV0XFSj7dmDrMhejgI5mI8mFXrpSlavG8u7LWiKBTBW521HzMRmcy5/W4BSxxUhhl1ZrzgR3QvswZJbjJdTZI6ZaxD/zAb5kaJUcKnjUm8ErOASM109Q/HPd6LRdiFrOIqdta/9mKAMFyp65C3KtrD/JM7AveeWep736LsrPsAxS3vD7+md5nK7gXbZSn4eNcx4mUGsZEho3wYVgbwOlAa/4tWokIEseUVRNRlovRcNBHTqCWH2hTOJDnCDX/Oc1fll4BgA9lWJKo0cpnHDVejjiTDnTblTNVj/a1vvXqWZ8k4FGrgKIxQlr8nOQ1zroBN7V5wvk9qp4lUZZQrGkGKtCNNzjf2bECA/RTkQITuaRdD/1gZa4S2K4/MMx7lqABJ3bCVx3X60At48YTLQ+QFn4sczTKXP+/IEPZI5ryh1glo3aCHsBmTwF23Tx6xNc7ouHWHz/JBAekTSJ5e0i72vIAL80sbO2iiWN4YmbokaMY+tOIM/Ri3c5rUsW1e8zV6+RdFKcbqDNIriKXWlHIATZcL3Syjv12XeMH3hRBVjHAmYDKGp7vpL7NKa/pUjtj4LXdXgaxgLEJ+BDQghhJSq8KP5ndiUqFJa+sJYvsowqdgOq9SDnLfNVPYJWy3Q6HP7KvC2VsFfx/HigKrMht8Swmk7EeP3tGk+Vfip9qYyyc8WbgRNNx89SA7yHlEV+B+I/fHgJMi+qayCDuT8d4KOR1PeBTwlEjbnD7szWDowJVl1SbEAWwfvRWRwnVJB2XwcAmm/Zi8AayO35oXvPAPjtZrFew+y2UWgu1ixhutfmmb5I8/KdFj/hRxJ4GiDzix9BZxnDjyUTHqYzsm/rd/35PVgSVpQs4vcVawMoOePLVKMZ1btEuLLdBFn3hOLFz+ugPJbaK2djStXL3fRnXRVodCt+Ncr4VyC7GHzhigQC4aS8lV74YbX8D5BtpnH9JxCOTAdQTa6b1uINwC577RhkYwWPUPUMQHkvRRC4/8IqgGyS9+GdKXxtxM8WxU6F+sv+w5B6rXluYSQIlQ6qld+JiHHv2iNxOYVvyIqDmSECGm17B/3SSJ4kPMnh20azDYYeuTTv4IQ14gqC+ZAsiKDHabZLVzMkp9pNAndcULLctRrkIqgmGsegu0MF5t81V27mYbOplg7xl8KWY6xuOaS3gfo2q8KeWhgA7Uuns14FD6H43jFvwit2rumbhGjzt9FmbcxFDR9T3FSM0Y2K9Bw5cIjPu/SKlstdfriVYBgb/4DN49q3iNNvtpQI73I7Np0y1Gxl2fy1QENmAQ/92i8bgD63CVGibhapHrgJwMJ+E1zk10LADPN1MKpHT1QhatN49YxBLyUrPJ4FYTYkijEYG6pwJ7iT70kN6uJIFsGl/SjTKlDbaIU6EEJLtM+2J+pFrpstuggvaVwhQvss9e52/SJYRk1gBzFymt7MHakz3yWeY22hBsvhx5TtTAVbIoQHlY+UfadO801Fo6c43KuB0PhSNnE1rlIkZi25gfiiufSrXtMZtJwJSBnm8xegfKcBqQT++v0i6l6j6WCDPtm+XAH8xmKr8WsHz3qOcGMUlt9MBDkskxcquH/3lN72u+BPUUdcwd6Tz0TQTQH1PptiqfzmYll0dcC4VmyvZyhRNOlAqtgJs/X5MPwWgZ163jlNM3qfzfTLgF1DjICKU9339XlECnil0kZtw2uf+HqmNK+wp5wxNy4Py8KRelRdur0G3zNOAC/8riRitSlkCCJF8Dd1cMfReP7Wgoklu2Gcszq9poBuOxDcaNpV5BmRU43IWsP/SItzicUNeOWbgAYyQ9ilu2UIsib4TyocV0/lCi7bsommTFPqFSvhXogkn5YyLD/itRffhzFu99CePSdCK8XDHkVKcgfgRvOeV8MP2+ougadtWjOa0G214gDLfJFYtGz+ewMPgbe+KpbC6cdZEPTIW605y2MUrLJ2zBUJEA650YyQjZZPHFrvgeyZhTgg9JyCloDu9YuDLPius4ZS7ebIQeTteGX81FCvLTvAjY7KA4bxNA16hZleiyLqP5yGlMf5FuRTCUFUmgZhFB7HDaqpD2vUbeeJUVbKhKfa/2njoH8nSlASmxmDmIUyVAWrN5G+WSYIcC3h1DhA5aPXwrtNb6Jr7pzlqEKt6xi88hNmEEfjGdHMhO+D/jAdWSDlK5x1uSQsHwcd4eY8mm94ou0L9V8Cdr/Xu+Y/bXjRvgphI6XquKeA2z7j13wl4Ln7jkUtGwXInqJYG9nCpyXSHZd6oSMuNmD41K/bd8Fm3jAmZGpAnETTugD6s1cLnwZUfC8QOcHU41ataXA/VLLvt5Q5cT+m0IObJjEVbF+7VF7C2K/s+btlXTLqAF2zRNrpkh+4A2sJMi6VXOmUsFyySVh3VS0uO7/6IZUyWpbZHWF2nuJj7A2qBy0OiONBiEzJhkGEtvIzyDGsN1XJTtg8Y91I9u4MwN1XOJKhjnf59X3A7nK2c/gQfGjuXMg+k8wK6IyKd8kFAt/gVDqt5npTkD4MKB6gar9Wnlr0Mjvgth9BC3Khdf9LREwflfsDBAtG42p8m1kCdZdEJkNLYJWiJNAjNZ0AzirVuGIHpNCfB1VrM/n1q82UiXEDb51lSkLHpIV+6oe5swZwTdkXTT9Ba//Ud7FffZrvAcpnoU3qDzZd2c6h5oRhSWyLn005vAKIz4IdMzj3QqWcyJexiOb83hnMKIPVHGHYSkOxFTIIViAYsin2EKmksvv9X8SpVyzX+4RXWz9b597TprL1wcQtinEHtqDfsboe8AqWO68TmyBx5o2QDmbvzYTrrqxKjkl07Y6lXRPHDqgACLVyfFPzAa+g4qhzeeJtRTFpOvhG/rYEzJ5qlFxH61TOMtRBHnT4T/NbQnkROuWiZ8mWpFLM2vcDGrg7ojx2KfObFp7wyrjVyZ1VHKXwBxpOYL/cozFbaaLYdW3WY71x5ylNGgaiOUqVp20Ui+N47uDjP1B3sbPMMJ8xnijlQQ2ecevIPYUePEaugUkvyx34pAuHdL35EB9j69CJgTL4td/Q3BflzbyEUL855jggbScMiyXo3e+l1/k2hIpDT0rER2lAVdn3MjOQStQnsdNEzEKmGeI1nDf2vWJHb0uezKnrFTNfMDtS7sgMQc5an2Q6FLIdSmUbudEtsqxXcUz2wq+E3MMv5FuYSh81m72WkOfffPBeqsQR2k6F2uR4JtBEB6JuKKP6RvFJA7USxYlhll5X8TN3MmRem0U/5fmoYHwYGm3xmPDufSL3HMJZ2J7qYckjqGZ/rSTjOOGdAoUaka1rpnmR7RTt9ksNVzuNvFLor/wJjtA8uIN6cF1j/osFs4IGOyxnxhHE6QEjznUr9CblXcvCsSlnsHw/+eY93pk/VKEsdZ+3m6JZv5CSJ5PQG1V0Fo2K1ieR1skSS5TxvYne1wPfJSmK/32n+qZAMt1rDyDaJzyV+03W4/DrY2hlowcajpLIULN+oSiUnmkPCmcd8OIIwxUvfTwe5+MWr5kArOiBGkLQHAaEUKxv+UdxdfMX1M5DvyJaVUhe53H8QMzoAFtESXxKhbQc1rM17LTyeazn7xuhCfQQtL4aXJeUMsVrlJ3HboOiOi5Fg1tt+fw43RIa0Cg0cT5iyV1E2voT79jtRkGvZu136/oweyFIL3N6tcR5bhKK+LZBWWAVyz5H38JcqNV9GCuW8aikcj7AZE/JpawJHVZrnKXQP3a+BhIlM1d+RJAI8sHP2Y4kZpvAjldRbIboJY+rfOPPMfw6cXZJoHa6j7D5Mr1PVnglNxtGUW6XAw+pw6GatDgisTlMHbprsonVbgtmZSd4gi2ZFVxC38PgjWNRxzK1OH3Ws0kj/qvjIdRGDtTp7BFanKN9kriT/PTwl57Yxy45u38EhzFwr0hs2tEO0+0sUx76g8Gp6BsmCl8L2Z56rVd5xL9wzTsUyA4a/HNnqyCkDhkg/2fK8NobshsFcovxA3VsuI6ZtbQmceOXSDoQ1ZuARhy23rStsijE96A2dGE7wJJ8pyhl0Q83GXAojgJlt17idfncVV4PNkgdxEzmf82HkFKDu1yn3hlfG+TCP1cESbfvgojQC/ahHMQSbFjvE5YemjVN8posQjVdoXaPqW00yFvR1HdCU6kBLwpQCTTR+gYqttGvksB7NYL9uMqhLT408QsNRZNumXruL+oFjfp3yMtRw3/41kPtCgSbs8xwSlbDnQ7gOYyVouwW026LGKvfPR5FWMpkrUbhjJYzj6IIgwvXdDofp0K1V/NQ9wHi7SQgLGeEi7Bu52LvKpfhwwt/wNqoxntv941kuaHX5aL0ENTJUywmURiP6bAue2dqTFW5XmHw2FudMZZde0hk+7+Vtt7ZmqGNuDspEJVuSMYttSfeYu300WrQeJ+bjSEcfhdySAAtrreDaqRH1Uk0hnBjrzaarIYUoKp8JGlfTLDZcW3CZS0Go0TxxgzCdv9UOeFpU/XB6EoEHkJWE9cvGdZan9uZ1AHrXPI+G9Giza7bPVF06OJ9079ovrIwRgO3augzO5iQrzlufCOtmaEK/EdinLunPVwzVpzFSj3QhQhhs4Vs1vX/hQlFtr8Z/IEXsog57NNe+zd5tqMXzgpinZ6kah+2E/eyekcf2Ft04zBuhX9wGj8Q6Q97p8GJKuLMHZkhPnKqyFFcMMMoc9YJCpWEH/chKBVAYdylm6TcaOZlQgcccSsdi9WAAXRGnvgdSoaIlIJWNRdioL6DTK+ERt67JKiwnVOKPkfNisBftMHeXCAbBfwOij2EL8EZ0c8Aq90QPhT50ZR43PrOEgwV6QHzjhs5Tdq9CdR7KIZ1kffwZdMMZ77ktu9ShHzHC5NtCZaC/cliFGjCxzqobmbkKCqjeQfS32buQzY3uWL6MSQf6+DH0yFD3sXSBx1wGnvZvM+6VouSGaAGG4mFch4GIMeO+LUDv30GK44wE4XrQv/ptb665ki8Ui77YM+FXK5nicUW/N88CCB4zE/k8+7d4oO3QbQeFZr9A8ixjwoYP4tEckvQqsbw9+GVCVzSHVeRHcJEUVuzwFgZpM1T2KbgexKdkYWp9JbLPjMqATlngQjFPTlvEPjy3/ct0KeS3DkhbZo16E5cUzqPrCafJIjL9QZ8h2+NRXpt1dFHUmutxK8GSHqucsHvpUGHphu80vabDnCoPBT3nHG0q+qeZBUQ=="      # noise.py
static var _dots: ImageTexture
static var far := 512.0
static var x := 0.0                                          # where the engine's zero lies on the map
static var z := 0.0
static var moves := 0
static var took := 0                                         # microseconds the last move took


## for `dotted` in planet.gdshaderinc: once, before anything is drawn
static func noise() -> void:
	RenderingServer.global_shader_parameter_set("world_noise", _noise())


static func _noise() -> ImageTexture:
	if _dots == null:
		_dots = ImageTexture.create_from_image(Image.create_from_data(64, 64, false, Image.FORMAT_R8, Marshalls.base64_to_raw(NOISE)))
	return _dots


static func short_way(dx: float) -> float:
	return fposmod(dx + ROUND * 0.5, ROUND) - ROUND * 0.5


## a place on the map, as the engine counts now
static func here(mx: float, mz: float, y := 0.0) -> Vector3:
	return Vector3(short_way(mx - x), y, mz - z)


static func map_x(p: Vector3) -> float:
	return fposmod(x + p.x, ROUND)


static func map_z(p: Vector3) -> float:
	return z + p.z


static func settle(mx: float, mz: float) -> void:
	if far > 1e9:                                            # for tests: it stays where it is, 0 on the map
		x = 0.0
		z = 0.0
		return
	x = fposmod(roundf(mx / STEP) * STEP, ROUND)
	z = roundf(mz / STEP) * STEP


## is the eye too far from zero? Then everything under `root` comes back to it. True: it did
static func follow(eye: Vector3, root: Node) -> bool:
	if maxf(absf(eye.x), absf(eye.z)) < far:
		return false
	shift(Vector3(roundf(eye.x / STEP) * STEP, 0.0, roundf(eye.z / STEP) * STEP), root)
	return true


static func shift(by: Vector3, root: Node) -> void:
	var t := Time.get_ticks_usec()
	x = fposmod(x + by.x, ROUND)
	z += by.z
	for n in root.get_children():
		if n.is_in_group("map"):                             # the lands count from their own zeros and only need to be told where those lie now
			n.position -= by
		elif n is Node3D:
			_back(n, by, false)
	took = Time.get_ticks_usec() - t
	moves += 1


## the node itself (its children come along, unless they said they wouldn't), and whatever its script remembers of places
static func _back(n: Node, by: Vector3, moved: bool) -> void:
	if n is Node3D and (not moved or n.top_level):
		n.position -= by
		moved = true
	if n.has_method("shifted"):                              # it knows itself what it remembers, which is the only sure way
		n.shifted(by)
	elif n is Node3D and n.get_script() and not n.is_in_group("counts_itself"):
		var eye: Vector3 = n.global_position + by
		for p: Dictionary in n.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var v: Variant = n.get(p.name)
				if v is Object:
					if v is RefCounted and v.has_method("shifted"):
						v.shifted(by)
					continue
				var w: Variant = _put(v, by, eye)
				if w != null:
					n.set(p.name, w)
	for c in n.get_children():
		_back(c, by, moved)


## A remembered place near this thing is as far from zero as the thing is, hundreds of metres; a direction or a distance is a few. So the number itself tells which it is
static func _is_place(v: Vector3, by: Vector3, near: Vector3) -> bool:
	return v.is_finite() and Vector2(v.x - near.x, v.z - near.z).length() < 60.0 and Vector2(v.x, v.z).length() > 200.0


static func _put(v: Variant, by: Vector3, near: Vector3) -> Variant:
	match typeof(v):
		TYPE_VECTOR3:
			return v - by if _is_place(v, by, near) else null
		TYPE_TRANSFORM3D:
			return Transform3D(v.basis, v.origin - by) if _is_place(v.origin, by, near) else null
		TYPE_ARRAY:
			for i in v.size():
				var w: Variant = _put(v[i], by, near)
				if w != null:
					v[i] = w
		TYPE_DICTIONARY:
			for k: Variant in v:
				var w: Variant = _put(v[k], by, near)
				if w != null:
					v[k] = w
		TYPE_PACKED_VECTOR3_ARRAY:
			var any := false
			for i in v.size():
				if _is_place(v[i], by, near):
					v[i] -= by
					any = true
			return v if any else null
	return null
