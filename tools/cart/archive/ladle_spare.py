"""Taken off the cart on 2026-12-24: a second ladle repeats the one in the cauldron. Not used by any build.
The finished model is still in art/cart/phone/kit_phone.glb and art/cart/cart_kit.glb at commit 920071b, as `Ladle_Spare`.
It hung on Slot_Rail_Right_4 and was built inside hanging() in kit.py like this:

    p = new('Ladle_Spare', slots['Slot_Rail_Right_4'])
    q = hook(rail['Right'], slots['Slot_Rail_Right_4'], d=X)
    p.sweep([q + Z * .006, q - Z * .12, q - Z * .25, q - Z * .285 + X * .012], rect(.013, .005, .0015), X, 'tool', cap=.001)
    p.lathe([(0, -.036), (.022, -.032), (.038, -.018), (.044, 0), (.041, .001), (.035, -.016), (.020, -.028), (0, -.032)], 14, q - Z * .288 + X * .052, Z, 'tool', True)
"""
