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
    seed=7,
)

# how light the wood, cloth, paint and metal of the photo-painted cart are: 1 = as painted, .8 darker, 1.2 lighter. Food and flames do not follow.
LIGHT = 1.0

# tears in the canopy cloth: side (0 front, 1 right, 2 back, 3 left), metres along the eave (x or y of the cart),
# metres down the slope from the ridge, half width, half height, shape number
HOLES = [
    (0, -1.00, .42, .150, .085, 4.4), (0, .28, .36, .120, .070, 3.2), (0, 1.36, .84, .175, .105, 4.6),
    (3, -.20, .62, .085, .150, .2), (2, .88, .66, .160, .095, 2.6), (2, -.70, .34, .095, .060, 4.2), (1, .22, .74, .110, .090, 3.0),
]
SLOPE = 1.36           # length of the slope from ridge to eave as the paint measures it


def tear(th, p):
    """Outline of a tear: distance from its middle, 1 on average. paint.osl has the same line."""
    return 1 + .20 * math.sin(3 * th + p) + .15 * math.sin(5 * th + 1.7 * p) + .13 * math.sin(9 * th + 2.3 * p)
