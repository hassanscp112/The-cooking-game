"""Every size of the cart in one place, in metres. Change a number, run
build_cart.py again, and the whole cart follows."""
import math
C = dict(
    # counter: real working height, so it is right for a standing cook and in VR
    counter_h=1.00, counter_th=0.07, counter_x=1.72, counter_y=0.74,   # x, y are half sizes
    rail_front=0.21, rail_end=0.30, rail_cross=0.10, bay_boards=5,
    # box under the counter
    body_x=1.50, body_y=0.47, body_z0=0.34,
    stud_l=-0.56, stud_r=0.33,
    # wheels
    big_r=0.43, big_x=0.93, big_spokes=12,
    small_r=0.31, small_x=-1.03, small_spokes=10,
    wheel_y=0.590, wheel_w=0.076,
    guard_gap=0.022, guard_th=0.028, guard_y0=0.475, guard_y1=0.668, guard_staves=13,
    # posts and roof
    post_x=1.52, post_y=0.63, post_w=0.118, post_top=2.40,
    roof_x=2.15, roof_y=1.18, eave_z=2.31, ridge_x=0.95, ridge_z=3.02,
    roof_dip=0.055, roof_sag=0.026,
    roof='straw',                       # what lies on the roof frame: 'straw', 'wood' or 'cloth' (roofs.py; the cloth is in base.py)
    valance=0.25, scallop=0.30,
    # what follows the depth of the cart
    mid_y=0,                            # half depth of the cupboard between the wheels where it stands out past the body; 0: it doesn't
    hub=0.115, axle_out=0.045,          # half length of a hub, and how far the axle looks out of it
    end_boards=7, floor_boards=7, drawer=0.52,
    end_bracket=0.27, handle_y=0.36, handle_tip=0.33, handle_bar=0.36,
    knee_y=0.52, king_foot=0.34,        # the knees from post to post across the cart, and the feet of the struts at the king posts
    seed=7,
)

# The thin cart (Hassan, 2026-12-27: "make the cart thinner so it becomes reachable from anywhere", "keep this cart ... so copy it and adjust it").
# Half as deep, just as long and high: from either side a light lean reaches the other edge. Nothing stands out past the counter's edge below it.
THIN = dict(
    counter_y=0.37, rail_front=0.11, bay_boards=3,
    body_x=1.47, body_y=0.19, mid_y=0.31, stud_l=-0.60, stud_r=0.385,
    big_r=0.40, small_r=0.30, wheel_y=0.262, hub=0.070, axle_out=0.018,
    guard_y0=0.195, guard_y1=0.362,
    post_y=0.28, post_top=2.53, roof_y=0.80,
    end_boards=3, floor_boards=3, drawer=0.30,
    end_bracket=0.12, handle_y=0.135, handle_tip=0.225, handle_bar=0.255,
    knee_y=0.17, king_foot=0.17,
)


def use(cart):
    """'wide' is the cart as it was first built and stays as it is, 'thin' the one of 27 December."""
    C.update(WIDE)
    C.update({'wide': {}, 'thin': THIN}[cart])
    C['cart'] = cart
    # metres down the slope from ridge to eave, for the grain of what lies on it: long sides, short ends
    C['slopes'] = (SLOPE, SLOPE) if cart == 'wide' else (math.hypot(C['roof_y'], C['ridge_z'] - C['eave_z']), SLOPE)


WIDE = dict(C)

# how light the wood, cloth, paint and metal of the photo-painted cart are: 1 = as painted, .8 darker, 1.2 lighter. Food and flames do not follow.
LIGHT = 1.0

# tears in the canopy cloth: side (0 front, 1 right, 2 back, 3 left), metres along the eave (x or y of the cart),
# metres down the slope from the ridge, half width, half height, shape number
HOLES = [
    (0, -1.00, .42, .150, .085, 4.4), (0, .28, .36, .120, .070, 3.2), (0, 1.36, .84, .175, .105, 4.6),
    (3, -.20, .62, .085, .150, .2), (2, .88, .66, .160, .095, 2.6), (2, -.70, .34, .095, .060, 4.2), (1, .22, .74, .110, .090, 3.0),
]
SLOPE = 1.36           # length of the slope from ridge to eave as the paint measures it


use('wide')


def tear(th, p):
    """Outline of a tear: distance from its middle, 1 on average. paint.osl has the same line."""
    return 1 + .20 * math.sin(3 * th + p) + .15 * math.sin(5 * th + 1.7 * p) + .13 * math.sin(9 * th + 2.3 * p)
