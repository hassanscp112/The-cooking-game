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
    small_r=0.31, small_x=-1.03, small_spokes=10, felloe=0.145, spoke=1.0,      # how deep a rim is for its radius, how stout its spokes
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
    # what follows the length of the cart
    cross_x=(-0.52, 0.30), beam_x=1.40, # beams across under the floor, and half the long one
    lamp_x=0.78, corner_x=1.50,         # the lanterns, and the corner where moss grows
    mid_stud=False,                     # a post in the middle of a long shelf
    lamp_rod=0.120,                     # how far under the plates its lanterns hang, but for the wide one
    notches=(),                         # how high above the counter the tops of the notches are in which the roof is held, see catch() in base.py
    sink=0,                             # how far posts and roof slide down for the road
)

# The thin cart. Hassan, 2026-12-27: "make the cart thinner so it becomes reachable from anywhere", "keep this cart ... so copy it and adjust it".
# Nothing stands out past the counter's edge below it.
# SLIM is its first size, 3.44 x 0.74 m. Hassan played it on 2026-12-29: "the cart is way too small". Kept in art/cart/archive.
SLIM = dict(
    counter_y=0.37, rail_front=0.11, bay_boards=3,
    body_x=1.47, body_y=0.19, mid_y=0.31, stud_l=-0.60, stud_r=0.385,
    big_r=0.40, small_r=0.30, wheel_y=0.262, hub=0.070, axle_out=0.018,
    guard_y0=0.195, guard_y1=0.362,
    post_y=0.28, post_top=2.53, roof_y=0.80,
    end_boards=3, floor_boards=3, drawer=0.30,
    end_bracket=0.12, handle_y=0.135, handle_tip=0.225, handle_bar=0.255,
    knee_y=0.17, king_foot=0.17, sink=0.80,
)
# LONG is the second, 4.30 x 0.82 m and heavier in every part. Hassan, 2026-12-29: "not longer but a bit wider / in a realstic way". Kept in the archive too.
LONG = dict(
    counter_x=2.15, counter_y=0.41, counter_th=0.085, rail_front=0.12, bay_boards=3,
    body_x=1.87, body_y=0.205, body_z0=0.28, mid_y=0.35, stud_l=-0.82, stud_r=0.62, mid_stud=True,
    big_r=0.41, big_x=1.18, small_r=0.33, small_x=-1.28, wheel_y=0.293, wheel_w=0.100, hub=0.085, axle_out=0.018, felloe=0.170, spoke=1.22,
    guard_y0=0.210, guard_y1=0.400,
    post_x=1.95, post_y=0.305, post_w=0.145, post_top=2.53,
    roof_x=2.56, roof_y=0.87, ridge_x=1.40, eave_z=2.31, ridge_z=3.05,
    end_boards=3, floor_boards=3, drawer=0.32,
    end_bracket=0.13, handle_y=0.145, handle_tip=0.25, handle_bar=0.285,
    knee_y=0.19, king_foot=0.18,
    cross_x=(-0.74, 0.535), beam_x=1.80, lamp_x=1.02, corner_x=1.90, sink=0.87,
)
# MID is the third, 3.44 x 1.20 m, Hassan's pick on 2026-12-29 until the evening: "make both 1.4m". Kept in the archive too.
MID = dict(
    counter_y=0.60, counter_th=0.085, rail_front=0.17, bay_boards=5,
    body_x=1.47, body_y=0.385, body_z0=0.28, mid_y=0.54, stud_l=-0.585, stud_r=0.40,
    big_r=0.41, big_x=0.96, small_r=0.33, small_x=-1.04, wheel_y=0.483, wheel_w=0.100, hub=0.085, axle_out=0.018, felloe=0.170, spoke=1.22,
    guard_y0=0.400, guard_y1=0.590,
    post_x=1.55, post_y=0.490, post_w=0.145, post_top=2.53,
    roof_x=2.15, roof_y=0.97, ridge_x=0.95, eave_z=2.31, ridge_z=3.05,
    end_boards=6, floor_boards=5, drawer=0.48,
    end_bracket=0.22, handle_y=0.29, handle_tip=0.31, handle_bar=0.34,
    knee_y=0.38, king_foot=0.28,
    cross_x=(-0.51, 0.315), sink=0.87,
)
# THIN is the one in the game: 3.44 x 1.40 m, as wide as the open cart it follows (Hassan, 2026-12-29: "make both 1.4m"), with the stout parts of LONG.
# In VR the cook reaches a little past the middle with a far lean, the rest from the other side.
# Limits: on the road, with posts and roof sunk and the flags out, at most 2.38 m high, 5.5 m long and the roof 2.2 m wide (the village's roofed bridge);
# nothing under 1.95 m within half a metre of the cook's edge.
THIN = dict(MID,
    counter_y=0.70, rail_front=0.20, bay_boards=6,
    body_y=0.485, mid_y=0.64, wheel_y=0.583, guard_y0=0.500, guard_y1=0.690,
    post_y=0.590, post_top=2.46, lamp_rod=0.050, roof_y=0.96,
    end_boards=7, floor_boards=6, drawer=0.55, end_bracket=0.27,
    knee_y=0.42, king_foot=0.32,
    # by hand on the road (Hassan's yes, 2026-12-29): the roof goes up in three heaves of 0.29 m, a tongue falls into a notch after each and lies in one below it too
    notches=(0.115, 0.405, 0.695, 0.985),
    loop_x=(-1.02, 0.98), pole_y=0.32, pole_z=0.215, loop_r=0.046,          # the rings under the floor for the horse's poles
    holder_x=1.75, holder_y=0.385, holder_z=0.80, holder_r=0.042,           # the forks in front that hold their ends
)


def use(cart):
    """'wide' is the cart as it was first built and stays as it is, 'thin' the one in the game, 'slim', 'long' and 'mid' the three before it."""
    C.update(WIDE)
    C.update({'wide': {}, 'thin': THIN, 'slim': SLIM, 'long': LONG, 'mid': MID}[cart])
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
