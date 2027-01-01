class_name Phone
## Is this a phone or a tablet? On those only the endless cooking is offered, and its clearing: no journey, no village, no great world (Hassan).
## PHONE=1 in the environment makes a computer play the phone's version, to look at it.

static var is_one := OS.has_feature("mobile") or OS.has_environment("PHONE")


static func here() -> bool:
	return is_one
