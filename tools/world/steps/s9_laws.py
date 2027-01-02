"""Helper of s9_details: what nature counts from day to day and from hour to hour, as plain sentences of arithmetic. They are text on purpose: details.json carries them, so the game reads and works them out itself (Godot: Expression; JavaScript: Function) and nobody has to write them a second time.

    EACH_DAY    worked out once a day, in this order. A name on the right that isn't worked out yet is the value of yesterday (snow, soil, warm_sum grow that way).
    EACH_HOUR   worked out for any hour, in this order, out of the day's values.
    FUNCTIONS   the few functions they use; ramp(x, a, b) is 0 at a, 1 at b, straight between (a may lie above b).

dt is how many days of nature pass in one day of the game: 1 here. If the game's year is shorter than 365 days, dt grows, and everything that needs time (ice, leaves, drying) keeps its season.
Where the laws come from:
- Sun and day length: geometry. Thirst of the air: Hargreaves 1985 (FAO 56, number 52).
- Snow: falls below about 1 C, melts 2 mm a day for every degree of the warm hours (Hock 2003: 2 to 6; tuned on 3,448 snow sticks in the Americas: 93 % of the days right, 95 % on 421 elsewhere). Fresh snow 100 kg a m3, old snow 300.
- Ice on still water: thickness squared grows with the cold (Stefan; 2.5 cm times the root of the degree days, 1.7 to 3.5 in books, less under snow). Water follows the air with a delay of ten days.
- Heat through the day: lowest at sunrise, highest at three (the same curve as s7_slopes).
- Dew, hoarfrost and mist: clear sky and little wind let the ground lose its heat (Monteith 1957; most dew at .5 to 1 m/s, hardly any above 3); cold air runs off the slopes into hollows (s7_slopes gives how much), so mist lies on flat ground and in hollows; it shades itself and warms slowly, half of it is gone an hour and a half after sunrise (220 weather stations, hour by hour)
- Leaves come with the sum of warmth above 5 C since the coldest day and go with short days and cold together (Delpierre 2009); numbers tuned on the Americas, proven elsewhere (s9_proof)."""
import numpy as np

FUNCTIONS = {'ramp(x,a,b)': 'clamp((x-a)/(b-a),0,1)', 'over(a,b)': '1 if a > b, else 0', 'pick(c,a,b)': 'a if c > 0, else b', 'wrap(x,n)': 'x brought into 0 to n, as a clock does', 'vapour(t)': '.6108*exp(17.27*t/(t+237.3)), kPa', 'clamp(x,a,b)': '', 'min max abs exp log sqrt pow sin cos tan asin acos': '', 'PI': ''}
_F = dict(ramp=lambda x, a, b: np.clip((x - a) / (b - a), 0., 1.), over=lambda a, b: np.where(np.greater(a, b), 1., 0.), pick=lambda c, a, b: np.where(np.greater(c, 0), a, b), wrap=lambda x, n: np.mod(x, n), vapour=lambda t: .6108 * np.exp(17.27 * np.maximum(t, -80.) / (np.maximum(t, -80.) + 237.3)),
          clamp=np.clip, min=np.minimum, max=np.maximum, abs=np.abs, exp=np.exp, log=np.log, sqrt=np.sqrt, pow=np.power, sin=np.sin, cos=np.cos, tan=np.tan, asin=np.arcsin, acos=np.arccos, PI=np.pi, __builtins__={})
_C = {}


def work(text, env):
    """One sentence worked out with the values in env (numbers or numpy arrays)."""
    if text not in _C: _C[text] = compile(text, text, 'eval')
    return eval(_C[text], _F, env)


# what the weather gives for a day: name: (unit, what, value if nobody gives it)
WEATHER = {'rain0': ('mm', 'rain of this day, snow counted as water', 0.), 'high': ('C', 'warmest hour', 15.), 'low': ('C', 'coldest hour', 5.), 'high_last': ('C', 'warmest hour of yesterday', None), 'low_next': ('C', 'coldest hour of tomorrow', None), 'cloud': ('0 to 1', 'sky covered', .5), 'wind': ('m/s', 'at 10 m, mean of the day', 3.),
           'wind_from': ('degrees', 'where it comes from, 0 north, 90 east', 270.), 'dew_point': ('C', 'so far the air can cool before water comes out', None), 'rain_from': ('hour', 'when it starts to rain', 14.), 'rain_hours': ('h', 'how long it rains', 3.), 'thunder': ('0 or 1', 'thunderstorm', 0.), 'foggy': ('0 or 1', 'fog of the whole land (not only in hollows)', 0.), 'dusty': ('0 or 1', 'sandstorm', 0.)}
# what the spot gives: name: (unit, what, value of open flat ground)
GROUND = {'slope': ('degrees', 'how steep', 0.), 'sunny_side': ('-1 to 1', '1 looks to the noon sun, -1 away from it', 0.), 'sun_share': ('share', 'sun that reaches this ground against flat open ground, shadows of hills and trees counted', 1.), 'open': ('0 to 1', 'share of the sky it sees; .15 under thick trees', 1.), 'trees': ('0 to 1', 'ground covered by crowns', 0.), 'edge': ('m', 'to the nearest edge between trees and open ground', 200.),
          'hollow': ('K', 'colder than the slopes on a clear still night', 0.), 'damp_spot': ('0 to 1', 'damp of this ground against the land around, .5 is the same', .5), 'water': ('m', 'to the nearest water', 500.), 'above': ('m', 'above that water', 5.), 'shelter': ('share', 'wind against open flat ground', 1.), 'deep': ('m', 'loose ground over the rock', 1.), 'burnt': ('years', 'since the last fire', 999.)}

EACH_DAY = [      # name, unit, what, sentence
    ('tilt', 'rad', 'height of the noon sun over the equator', '-.4091*cos(2*PI*(day+10)/365)'),
    ('half', 'rad', 'half the day as an angle', 'acos(clamp((-.0145-sin(lat*PI/180)*sin(tilt))/max(cos(lat*PI/180)*cos(tilt),.001),-1,1))'),
    ('longer', 'minutes', 'how much longer this day is than yesterday', '(24/PI*half-length)*60/dt'),
    ('length', 'h', 'from sunrise to sunset', '24/PI*half'),
    ('middle', 'C', 'mean of the day', '(high+low)/2'),
    ('thirst', 'mm', 'water that the air could drink', 'max(.0353*(half*sin(lat*PI/180)*sin(tilt)+cos(lat*PI/180)*cos(tilt)*sin(half))*(middle+17.8)*sqrt(max(high-low,.5)),0)'),
    ('flakes', '0 to 1', 'share that falls as snow', 'ramp(middle,2.5,-.5)'),
    ('thaw', 'mm', 'snow that melts today', 'min(snow,2*max(middle+.15*(high-low),0)*dt)'),
    ('snow', 'mm', 'snow lying, as water', 'snow+rain0*flakes-thaw'),
    ('snow_age', 'days', 'since it last snowed', '(snow_age+dt)*(1-over(rain0*flakes,2))'),
    ('snow_cm', 'cm', 'how deep the snow is', 'snow/(1+2*min(snow_age/10,1))'),
    ('pond', 'C', 'still water near the top', 'max(pond+(middle-pond)*(1-exp(-dt/10)),0)'),
    ('ice', 'cm', 'ice on still water', 'max(sqrt(ice*ice+6.25*dt*max(-middle,0)*over(.6,pond))-.9*dt*max(middle,0),0)'),
    ('frozen', 'cm', 'how deep the ground is frozen', 'max(sqrt(frozen*frozen+30*dt*max(-middle,0)*exp(-snow_cm/15))-3*dt*max(middle,0),0)'),
    ('flow_in', 'mm', 'water that reaches the ground', 'rain0*(1-flakes)+thaw'),
    ('soil', '0 to 1', 'water in the upper ground', 'clamp(soil+(flow_in-thirst*dt*min(1.4*soil,1))/100,0,1)'),
    ('river', 'mm', 'how swollen the brooks are', 'river*exp(-dt/3)+flow_in*ramp(soil,.3,.9)'),
    ('rain3', 'mm', 'rain of the last days, fading with 3 days', 'rain3*exp(-dt/3)+rain0'),
    ('rain10', 'mm', 'the same, fading with 10 days', 'rain10*exp(-dt/10)+rain0'),
    ('rain30', 'mm', 'the same, fading with 30 days', 'rain30*exp(-dt/30)+rain0'),
    ('dry_before', 'days', 'dry days up to yesterday', 'dry_days'),
    ('dry_days', 'days', 'since it last rained 1 mm', '(dry_days+dt)*(1-over(rain0,1))'),
    ('since_cold', 'days', 'since the coldest day of the year', 'wrap(day-cold_day,365)'),
    ('warm_sum', 'C days', 'warmth above 5 C since the coldest day', 'warm_sum*over(since_cold,dt)+max(middle-5,0)*dt'),
    ('cool_sum', 'C days', 'cold below 20 C since the days got short, more the shorter they are', 'pick(over(since_cold,150)*over(13.5,length),cool_sum+max(20-middle,0)*ramp(length,14.5,11.5)*over(0,longer)*dt,0)'),
    ('week', 'C', 'mean of about the last week', 'week+(middle-week)*(1-exp(-dt/5))'),
    ('chill', 'K', 'how much colder today is than that week', 'week-middle'),
    ('frosts', 'nights', 'nights of frost since midsummer', 'pick(over(since_cold,182)*over(182+dt*1.5,since_cold),0,frosts)+over(0,low)*dt'),
    ('leaves', '0 to 1', 'leaves on trees that are bare in winter', 'min(ramp(warm_sum,LEAF_A,LEAF_B),pick(over(since_cold,150),1-ramp(cool_sum,FALL_A,FALL_B),1))*over(length,8)'),
    ('colour', '0 to 1', 'autumn colour of these leaves', 'over(since_cold,150)*ramp(cool_sum,FALL_A-130,FALL_A)*ramp(cool_sum,FALL_B+60,FALL_B)'),
    ('moon_age', 'days', 'since new moon, full at 14.8', 'wrap(moon_age+dt,29.53)'),
    ('moon', '0 to 1', 'lit part of the moon', '(1-cos(2*PI*moon_age/29.53))/2'),
    ('spring_tide', '0 to 1', 'strength of the tides, 1 at full and new moon', '(1+cos(4*PI*moon_age/29.53))/2')]
LEAF = dict(LEAF_A=80, LEAF_B=200, FALL_A=220, FALL_B=380)                          # C days. Tuned in s9_proof
EACH_DAY = [(a, b, c, d if not any(k in d for k in LEAF) else __import__('re').sub('|'.join(LEAF), lambda m: str(LEAF[m.group()]), d)) for a, b, c, d in EACH_DAY]

EACH_HOUR = [
    ('since_rise', 'h', 'since sunrise, 0 to 24', 'wrap(hour-12+length/2,24)'),
    ('since_set', 'h', 'since sunset, 0 to 24', 'wrap(hour-12-length/2,24)'),
    ('dawn', 'h', 'after sunrise (+) or before it (-)', 'wrap(since_rise+12,24)-12'),
    ('dusk', 'h', 'after sunset (+) or before it (-)', 'wrap(since_set+12,24)-12'),
    ('sun', 'degrees', 'height of the sun', 'asin(sin(lat*PI/180)*sin(tilt)+cos(lat*PI/180)*cos(tilt)*cos(PI*(hour-12)/12))*180/PI'),
    ('rising', 'h', 'hours from sunrise to the warmest hour', 'max(3+length/2,3)'),
    ('early', '0 or 1', 'before sunrise', 'over(12-length/2,hour)'),
    ('temp', 'C', 'air at the height of the chest', 'pick(over(rising,since_rise)*(1-early),low+(high-low)*(1-cos(PI*since_rise/rising))/2,pick(early,low,low_next)+(pick(early,high_last,high)-pick(early,low,low_next))*(1+cos(PI*clamp((since_rise-rising)/(24-rising),0,1)))/2)'),
    ('wet_air', '%', 'moisture of the air, 100 is as much as it can hold', '100*vapour(min(dew_point,temp))/vapour(temp)'),
    ('breeze', 'm/s', 'wind that one feels at this spot', '.75*wind*shelter*(1+.35*cos(PI*(hour-14)/12))'),
    ('clear', '0 to 1', 'clear sky', 'ramp(cloud,.8,.25)'),
    ('still', '0 to 1', 'hardly any wind', 'ramp(breeze,3,1)'),
    ('chilled', '0 to 1', 'how far the night has cooled the ground', 'pick(over(0,sun),ramp(since_set,0,5),ramp(since_rise,4,1.5))'),
    ('spot', 'C', 'air at this spot: hollows are colder on clear still nights', 'temp-hollow*clear*still*chilled'),
    ('skin', 'C', 'grass and bare ground at the surface', 'spot-4*clear*still*open*chilled+20*max(sin(sun*PI/180),0)*(1-.75*cloud)*sun_share*(1-.6*soil)*over(1,snow)'),
    ('damp', '0 to 1', 'damp of the ground here', 'clamp(soil+damp_spot-.5,0,1)'),
    ('raining', '0 or 1', 'it rains or snows now', 'over(rain0,.2)*over(hour,rain_from)*over(rain_from+rain_hours,hour)'),
    ('since_rain', 'h', 'since the last rain', 'pick(over(rain0,.2)*over(hour,rain_from+rain_hours),hour-rain_from-rain_hours,pick(raining,0,24*pick(over(rain0,.2),dry_before+1,dry_days)+hour))'),
    ('dew', '0 to 1', 'dew on grass and webs', 'ramp(dew_point-skin,-.5,2)*chilled*open*over(skin,0)*(1-raining)*over(1,snow)'),
    ('hoar', '0 to 1', 'white frost', 'ramp(dew_point-skin,-1.5,1.5)*chilled*open*over(0,skin)*(1-raining)'),
    ('mist', '0 to 1', 'mist lying on the ground', 'max(foggy*ramp(sun,40,10),ramp(dew_point-pick(over(5,since_rise),min(spot,low+.35*(spot-low)),spot),-.8,3.5)*pick(over(0,sun),ramp(since_set,0,5),ramp(sun,45,5))*still*(.5+.5*clear)*ramp(damp,.25,.6)*max(ramp(slope,8,2),ramp(hollow,.4,2)))*(1-raining)'),
    ('steam', '0 to 1', 'water that smokes', 'ramp(pond-spot,5,11)*ramp(wet_air,55,80)*over(.5,ice)*ramp(breeze,5,2)'),
    ('moon_height', 'degrees', 'of the moon', 'asin(cos(lat*PI/180)*cos(PI*(hour-12)/12-2*PI*moon_age/29.53))*180/PI'),
    ('moonlight', '0 to 1', 'light of the moon', 'moon*ramp(moon_height,0,20)*(1-cloud)*ramp(sun,-4,-12)'),
    ('dark', '0 to 1', 'night', 'ramp(sun,-2,-12)'),
    ('stars', '0 to 1', 'how well one sees the stars', 'ramp(sun,-10,-17)*clear*(1-.8*moonlight)'),
    ('ebb', '0 to 1', '1 at low tide, 0 at high tide', '(1-cos(2*(PI*(hour-12)/12-2*PI*moon_age/29.53)))/2'),
    ('boil', 'C', 'heat at which water boils', '100-up/300')]


def days(place, weather, years=2):
    """All days of a year, worked out from a year of weather {name: (365, ...)}. The year runs `years` times, so snow, soil and warmth have a past. -> {name: (365, ...)}"""
    W = dict(weather); n = len(W['rain0']); shape = np.shape(W['rain0'])[1:]; like = lambda v: np.broadcast_to(np.asarray(v, 'f8'), (n,) + shape)
    for k, (_, _, d) in WEATHER.items():
        if k not in W and d is not None: W[k] = d
    W.setdefault('dew_point', np.asarray(W['low']) - 1.); W = {k: like(v) for k, v in W.items()}; W.setdefault('high_last', np.roll(W['high'], 1, 0)); W.setdefault('low_next', np.roll(W['low'], -1, 0))
    E = {k: np.asarray(v, 'f8') for k, v in place.items() if k[0] != '_' and not isinstance(v, (str, list, dict, tuple)) and v is not None}; E.setdefault('dt', 1.); E.update({a: np.zeros(shape) for a, *_ in EACH_DAY}); E.update(soil=np.full(shape, .5), pond=np.maximum(E.get('mean', np.array(8.)) * np.ones(shape), 0), week=E.get('mean', np.array(8.)) * np.ones(shape), moon_age=np.asarray(place.get('moon_age', 0.)) * np.ones(shape)); out = {a: np.empty((n,) + shape) for a, *_ in EACH_DAY}
    for y in range(years):
        for d in range(n):
            E['day'] = float(d); E.update({k: v[d] for k, v in W.items()})
            for a, _, _, text in EACH_DAY: E[a] = work(text, E)
            if y == years - 1:
                for a in out: out[a][d] = E[a]
    return {**W, **out, 'day': like(np.arange(n).reshape((n,) + (1,) * len(shape)))}


def hour(place, ground, day, hours):
    """Everything at these hours of a day (or of many days, if the values of day are arrays that fit). -> one dict with all names"""
    E = {k: np.asarray(v, 'f8') for k, v in place.items() if k[0] != '_' and not isinstance(v, (str, list, dict, tuple)) and v is not None}; E.setdefault('dt', 1.)
    E.update({k: np.asarray(g[2], 'f8') for k, g in GROUND.items()}); E.update(day); E.update({k: np.asarray(v, 'f8') for k, v in (ground or {}).items() if k in GROUND}); E['hour'] = np.asarray(hours, 'f8')
    for a, _, _, text in EACH_HOUR: E[a] = work(text, E)
    return E
