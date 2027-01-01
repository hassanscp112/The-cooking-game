"""The air of step 4: a real weather model (JAX-GCM 'jcm' with SPEEDY physics, Apache licence) over OUR ground.

jcm gives the moving air, clouds, rain and radiation. What lies below is made here, because jcm takes land warmth, snow, wet soil and reflection
out of files about the Earth, and our worlds have no such files. `Ground` is the exchange between air and ground, `Air` runs the whole thing.
Land, sea ice and open water are three separate floors under every cell. Land has a skin, a metre of soil, a bucket of water, snow and plants;
plants grow where a year brings rain and warmth, and they change reflection, roughness and how much water goes back up."""
import os, sys, time
import numpy as np

DAYS = np.array([31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]); MID = np.cumsum(DAYS) - DAYS / 2
MONTH = np.repeat(np.arange(12), DAYS)

# Numbers of the ground. Everything in metres, seconds, kelvin, watts, kilograms.
GROUND = dict(
    gust=4.3,            # m/s, wind that blows even when the mean wind is nothing
    cd_sea=0.75e-3, ch_sea=0.956e-3, cd_ice=1.3e-3, ch_ice=1.1e-3,           # exchange with the lowest layer of the air (its middle is at 400 m)
    z_bare=0.02, z_grass=0.06, z_forest=1.2,                                # m, roughness
    ch_land=1.25,        # heat goes this much better than the plain log law says
    unstable=0.64, dtheta=1.5,                                              # SPEEDY's: warm ground helps the exchange by this share, fully at so many K
    stable=3.0, stable_min=0.06, stable_sea=3.0,                            # cold ground chokes it: 1 / (1 + stable * Richardson number)
    hill=1.0,            # drag of hills too small for the grid: 0.001 * hill * (height spread / 200 m)
    rs=70.0,             # s/m, how hard leaves hold back their water
    bucket_bare=80.0, bucket_forest=250.0,                                  # mm of water the roots can reach
    dry=0.6,             # below this share of the bucket the water comes up more slowly
    soil_heat=2.5e6, skin_heat=1.0e5, ice_heat=4.0e5,                       # J/m2/K
    k_soil=7.0, k_snow=0.30, snow_dense=250.0, k_ice=2.2, ice_thick=2.0,    # W/m2/K, W/m/K, kg/m3, W/m/K, m
    sprout=(0.15, 0.5), woods=(0.5, 1.0),   # rain of a year as share of what the sun could dry up: from the first grass to a full cover, and from the first trees to a full forest (arid, half dry, moist in the United Nations' classes)
    a_desert=0.36, a_grass=0.19, a_forest=0.12, a_snow=0.72, a_snow_forest=0.33, a_sea=0.07, a_ice=0.60,
    snow_full=15.0,      # mm of water at which half the ground is white
    stirred=1.0,         # over water the lowest air is one stirred layer, so heat stops flowing when both are as warm at the same height. 0: SPEEDY's guess, which leaves the air 400 m up 2.5 K too warm
    brisk=0.0, cool=1.5, # 1/day and K: trade-wind clouds and drying rain keep the lowest kilometre over water stirred and a little cooler than the water; this pulls it there so fast
    smooth=1.0,          # how much the finest waves of the mountains are taken away
)
# Numbers of the free air: what the model leaves out (0 switches a law off).
FREE = dict(
    wall=0.0,            # mountains count higher than their mean by so many spreads (std of the height inside a cell): a narrow range is still a wall
    block=0.0,           # air caught below the tops of rough land loses speed: 1/s = block * 2e-5 * wind * share of the layer below the tops
    tops=1.5,            # the tops, in spreads
    wave=0.0,            # waves over mountains carry drag up to where they break: stress = wave * 4e-6 * rho * N * U * h2, h = 2 spreads, at most .7 U / N
    stir=2.0, fill=0.7, fill_up=0.0, # tall clouds after Betts and Miller (Frierson 2007): in so many hours they bring the column to the warmth of rising wet air, filled with water to the share `fill` at the ground and less by `fill_up` at the top of the air. They rain only where there is more than that. 0: SPEEDY's own
    sea_old=0.0, land_old=0.0, # share of SPEEDY's own tall clouds beside these, 0 to 1, over water and over land
    coast=0.0, slope=0.0,# K, head start of the air that feeds tall clouds: where land and water share a cell (the sea breeze of every day lifts it), and where hills too small for the grid do (full at 400 m of spread)
    mix=0.05,            # share of the air around that a rising cloud takes in on each km: dry air kills it
    thin=0.0, full=0.0,  # tall clouds die in dry air: no cloud below this relative humidity of the air between 1.5 and 5 km, full strength above that one
    knead=0.0,           # hours in which low clouds even out the wind between the lowest kilometre and the one above it, wherever such clouds can rise (0: never). SPEEDY leaves this out, so its trade winds blow too hard at 1500 m
    lift=0.0,            # tall clouds stir the wind: share of the cloud's mass flux
    calm=6.0, calm_order=4.0, calm_div=2.4, calm_div_order=4.0,               # hours in which the finest waves fade, and how steeply less the longer ones (4: with the 8th power of the wave number)
    wash=0.0,            # falling rain dries up again in the lowest kilometre: this share of it, times how far the air there is from full. It cools the air, so the wind under rain is fresh
    high=0.05,            # 1 / days, pull of the high air (above 12 km) to the warmth of ozone air; the model's own ozone is too crude there
)
# The high air by latitude and season, the same on every world: K = a + b x2 + c x4 + (d x + e x3) cos t + (f x + g x3) sin t, x = sine of latitude, t = time of the year.
HIGH = ((205.3, 34.4, -30.0, 14.6, -39.2, 7.1, -14.1), (191.0, 74.3, -55.4, 12.5, -28.7, 10.5, -21.0), (219.2, -4.0, -1.2, 3.7, -14.7, 5.2, -14.2))      # at 25, 95 and 200 hPa, out of the half of the globe with little land, where mountains don't stir it
AIR = 1011.0                                    # hPa, mean pressure at the height of the sea: as much air as the Earth has
LV, LS, LF, SB = 2.501e6, 2.834e6, 3.33e5, 5.67e-8


def remap(to, frm):
    """Share of every cell of `frm` in every cell of `to` (edges, ascending); rows sum to 1."""
    m = np.clip(np.minimum(to[1:, None], frm[None, 1:]) - np.maximum(to[:-1, None], frm[None, :-1]), 0, None); return m / np.maximum(m.sum(1, keepdims=True), 1e-30)


class Grid:
    """Our grids (row 0 north, column 0 at 180 W) to the model's (lon from 0, lat from the south, lon first) and back."""
    def __init__(self, nlat, nlon):
        x, wt = np.polynomial.legendre.leggauss(nlat); self.lat = np.degrees(np.arcsin(x)); self.lon = np.arange(nlon) * 360 / nlon
        self.sin = np.concatenate([[-1], np.cumsum(wt) - 1]); self.sin[-1] = 1; self.n, self.m = nlat, nlon; self._r = {}

    def _maps(self, n, m):
        if (n, m) not in self._r:
            la = remap(self.sin, np.sin(np.radians(np.linspace(-90, 90, n + 1))))
            d = 360 / self.m; e = np.arange(self.m + 1) * d - d / 2; f = np.linspace(-180, 180, m + 1); lo = remap(e, np.concatenate([f, f[1:] + 360]))
            self._r[n, m] = la, lo[:, :m] + lo[:, m:]
        return self._r[n, m]

    def to(self, a):
        a = np.asarray(a, 'f8'); la, lo = self._maps(*a.shape[-2:]); return np.einsum('xc,...rc,yr->...xy', lo, a[..., ::-1, :], la, optimize=True)

    def back(self, a, n=256, m=512):
        from scipy.ndimage import map_coordinates
        a = np.asarray(a, 'f8'); s = a.shape; a = a.reshape(-1, self.m, self.n)
        lat = 90 - (np.arange(n) + .5) * 180 / n; lon = ((np.arange(m) + .5) * 360 / m - 180) % 360
        Y, X = np.meshgrid(np.interp(lat, self.lat, np.arange(self.n)), lon / (360 / self.m) + 3, indexing='ij')
        return np.stack([map_coordinates(np.pad(b, ((3, 3), (0, 0)), mode='wrap').T, [Y, X], order=1, mode='nearest') for b in a]).reshape(s[:-2] + (n, m))


class Air:
    def __init__(self, height, land, sst, ice, T=42, layers=8, dt=30, ground=None, physics=None, free=None):
        """height (f), land (f), sst (c, 12 months, C), ice (c, 12 months). ground, free and physics: numbers to change."""
        import jax, jax.numpy as jnp, jax_datetime as jdt
        from jcm.physics.speedy.speedy_coords import get_speedy_coords
        self.g = g = {**GROUND, **(ground or {})}; self.free = a = {**FREE, **(free or {})}; self.dt = dt * 60; self.T = T
        self.coords = get_speedy_coords(layers=layers, spectral_truncation=T); h = self.coords.horizontal
        self.grid = G = Grid(h.nodal_shape[1], h.nodal_shape[0])
        up = np.where(land > 0, np.maximum(height, 0), 0.)
        z = G.to(up); self.land = f = np.clip(G.to(land > 0), 0, 1); f[f < .02] = 0; f[f > .98] = 1; self.lake = np.where(f > 0, np.minimum(G.to(land == 2) / np.maximum(f, .02), 1), 0)
        self.spread = np.sqrt(np.maximum(G.to(up ** 2) - z ** 2, 0))
        n = np.arange(h.modal_shape[1]); k = np.exp(-g['smooth'] * (n * (n + 1) / (T * (T + 1))) ** 2) * (n <= T)
        self.orog = np.asarray(h.to_nodal(h.to_modal(jnp.asarray(z + a['wall'] * self.spread)) * k)); self.orog_true = z
        open_sea = np.maximum(G.to(np.broadcast_to(land == 0, height.shape)), 1e-6)
        self.sst = G.to(sst) + 273.15; self.ice = np.clip(G.to(ice), 0, 1)
        self._build(physics or {}, layers)
        self.start_date = jdt.to_datetime('2001-01-01'); self._day = jax.jit(self._make_day())

    # ---------------------------------------------------------------- what the ground does to the air
    def _build(self, physics, layers):
        import jax.numpy as jnp, jcm, jcm.constants as c, dataclasses, yaml
        from typing import ClassVar
        from jcm.model import Model
        from jcm.terrain import TerrainData
        from jcm.physics.composable_physics import ComposablePhysics
        from jcm.physics_interface import PhysicsTendency
        from jcm.physics.clouds.speedy_humidity import get_qsat
        from jcm.physics.speedy import speedy_terms as st
        from jcm.physics.speedy.params import Parameters
        from jcm.physics.speedy.speedy_coords import PBL_TOP_SIGMA, interp_to_sigma
        g, dts, shape = self.g, float(self.dt), self.coords.horizontal.nodal_shape
        # the tuning published with the model (speedy-t31.yaml, fitted on world means), then our own changes
        tuned = yaml.safe_load(open(os.path.dirname(jcm.__file__) + '/config/configuration/speedy-t31.yaml'))['physics']['terms']
        names = {'sw_params': 'shortwave_radiation', 'mod_radcon_params': 'mod_radcon', 'convection_params': 'convection', 'condensation_params': 'condensation', 'surface_params': 'surface_flux', 'vdiff_params': 'vertical_diffusion'}
        new = {'mod_radcon': {}}
        for block in tuned.values():
            for rec, vals in block.items(): new.setdefault(names[rec], {}).update(vals)
        new['mod_radcon'].update(albsea=g['a_sea'], albice=g['a_ice'])
        for rec, vals in physics.items(): new.setdefault(rec, {}).update(vals)
        p = Parameters.default(); p = dataclasses.replace(p, **{rec: dataclasses.replace(getattr(p, rec), **{k: jnp.array(float(v)) for k, v in vals.items()}) for rec, vals in new.items()})
        self.p = p; ftemp0, em = float(p.surface_flux.ftemp0), float(p.mod_radcon.emisfc); KEYS = ('skin', 'soil', 'ice', 'wet', 'pass', 'rough', 'hill', 'white', 'alb', 'high0', 'high1', 'high2'); a = self.free
        sigma, edges = np.asarray(self.coords.vertical.centers), np.asarray(self.coords.vertical.boundaries); dsig = np.diff(edges)

        class Ground(st.SpeedyTermBase):
            name: ClassVar[str] = 'speedy_surface_flux'
            category: ClassVar[str] = 'surface'

            def augment_probe_forcing(self, forcing): return forcing.copy(slim_properties={k: jnp.ones(shape) for k in KEYS})

            def __call__(self, state, diagnostics, forcing, terrain):
                our = forcing.slim_properties; data = self._build_data(diagnostics); sc = data.speedy_coords
                sun, sky = data.shortwave_rad.rsds, data.surface_flux.rlds
                ps = state.normalized_surface_pressure; ta = state.temperature; qa = state.specific_humidity[-1]; u, v = state.u_wind[-1], state.v_wind[-1]
                z = jnp.maximum(state.geopotential[-1] / c.grav - terrain.orog, 100.)
                V2 = .9 * (u * u + v * v) + g['gust'] ** 2; V = jnp.sqrt(V2)
                tref = interp_to_sigma(ta, sc.fsg, PBL_TOP_SIGMA); s = sc.sigl
                lapse = (jnp.log(.99) - s[-1]) / (s[-1] - jnp.log(PBL_TOP_SIGMA)) * (ta[-1] - tref)        # how much warmer it gets down to the ground, as it is
                stir = ta[-1] + c.grav * z / c.cpd                                                       # and if the layer were stirred
                near = jnp.where(ta[-1] > tref, ftemp0 * (ta[-1] + lapse) + (1 - ftemp0) * stir, ta[-1])
                rho = c.p0 * ps / (c.rd * near); f = terrain.fmask; ci = jnp.clip(forcing.sice_am, 0, 1)
                lg = jnp.log(z / our['rough']); cd = .16 / lg ** 2 + 1e-3 * g['hill'] * our['hill'] / 200; ch = .16 / (lg * (lg + 2.3)) * g['ch_land']

                def floor(ts, base, k, heat, alb, cd, ch, wet, rs, lat, white=None, water=0.):
                    d = ts - stir; ri = -c.grav * z * d / (ta[-1] * V2)
                    fh = jnp.where(d > 0, 1 + g['unstable'] * jnp.minimum(d, g['dtheta']) / g['dtheta'], jnp.maximum(1 / (1 + (g['stable_sea'] if water else g['stable']) * jnp.maximum(ri, 0)), g['stable_min']))
                    fm = jnp.where(d > 0, fh, jnp.sqrt(fh)); x = rho * ch * V * fh; b = wet / (1 + rs * ch * V * fh)
                    q0 = get_qsat(ts, ps, 1.0) / 1000; air = water * stir + (1 - water) * jnp.where(d > 0, near, jnp.minimum(near, stir))
                    sh = x * c.cpd * (ts - air); ev = x * b * (q0 - qa); up = em * SB * ts ** 4; melt = jnp.zeros_like(ts)
                    if heat:
                        dq = get_qsat(ts + 1, ps, 1.0) / 1000 - q0; A = heat / dts + k + 4 * up / ts + x * (c.cpd + lat * b * dq)
                        free = jnp.clip((sun * (1 - alb) + sky - up - sh - lat * ev - k * (ts - base)) / A, -8, 8)
                        over = jnp.maximum(ts + free - 273.15, 0) * white; dT = free - over; melt = A * over / LF           # where snow lies nothing gets warmer than 0 C, it melts
                        sh = sh + x * c.cpd * dT; ev = ev + x * b * dq * dT; up = up + 4 * up / ts * dT; ts = ts + dT
                    return dict(ts=ts, sh=sh, ev=ev, lh=lat * ev, up=up, down=k * (ts - base), drag=rho * cd * V * fm, fm=fm, melt=melt, stir=d > 0)

                sea = floor(forcing.sea_surface_temperature, 0., 0., 0, g['a_sea'], g['cd_sea'], g['ch_sea'], 1., 0., LV, water=g['stirred'])
                ice = floor(our['ice'], 271.35, g['k_ice'] / g['ice_thick'], g['ice_heat'], g['a_ice'], g['cd_ice'], g['ch_ice'], 1., 0., LS, 1.)
                lnd = floor(our['skin'], our['soil'], our['pass'], g['skin_heat'], our['alb'], cd, ch, our['wet'], g['rs'] * (1 - our['white']), LV, our['white'])
                if g['brisk'] > 0: sea['sh'] = sea['sh'] + g['brisk'] / 86400 * c.cpd * c.p0 * ps / c.grav * .1 * (forcing.sea_surface_temperature - g['cool'] - stir)
                mix = lambda a, b, d: f * a + (1 - f) * (ci * b + (1 - ci) * d); m = {k: mix(lnd[k], ice[k], sea[k]) for k in ('ts', 'sh', 'ev', 'lh', 'up', 'drag')}
                sf = data.surface_flux.copy(ustr=-m['drag'] * u, vstr=-m['drag'] * v, shf=m['sh'], evap=m['ev'] * 1000, rlus=m['up'], tsfc=m['ts'], tskin=m['ts'], u0=u, v0=v, t0=near, q0=qa * 1000,
                                            hfluxn=sun * (1 - data.mod_radcon.albsfc) + sky - m['up'] - m['sh'] - m['lh'])
                out = st._diagnostics_from_data(diagnostics, data.copy(surface_flux=sf))
                # wind at 10 m: what the log law leaves of the wind in the middle of the lowest layer, for every floor by itself. Over land first down to 40 m over what grows there, from there over an open place, as weather stations stand (so do the weather services)
                r = lambda z0, t: jnp.log(10 / z0) / jnp.log(z / z0) * t['fm'] ** .5; zo = jnp.minimum(our['rough'], .03); rl = jnp.log(40 / our['rough']) / lg * jnp.log(10 / zo) / jnp.log(40 / zo) * lnd['fm'] ** .5; ri, rs = r(1e-3, ice), r(1e-4, sea); w10 = mix(rl, ri, rs)
                t2 = lambda t: t['ts'] + .6 * (jnp.where(t['stir'], near, jnp.minimum(near, stir)) - t['ts'])
                tw = forcing.sea_surface_temperature; t2s = t2(sea) * (1 - g['stirred']) + g['stirred'] * (tw + .65 * (stir - tw))
                fallen = (data.convection.precnv + data.condensation.precls) / 1000
                out['ground'] = dict(skin=lnd['ts'], ice=ice['ts'], down=lnd['down'], ev=lnd['ev'], melt=lnd['melt'], u10=w10 * u, v10=w10 * v, t2=mix(t2(lnd), t2(ice), t2s), t2l=t2(lnd), chill=jnp.maximum(stir - lnd['ts'], 0), stir=stir,
                                     uL=rl * u, vL=rl * v, uI=ri * u, vI=ri * v, uS=rs * u, vS=rs * v, tL=t2(lnd), tI=t2(ice), tS=t2s,
                                     lw=sky - m['up'], lhf=m['lh'], sw=data.shortwave_rad.rsns, olr=data.longwave_rad.ftop, swt=data.shortwave_rad.ftop, cloud=data.shortwave_rad.cloudc, dew=jnp.maximum(sun * (1 - our['alb']) + sky - lnd['up'], 0) / LV, sun=sun, drag=m['drag'], sh=m['sh'], evall=m['ev'])
                back = a['wash'] * jnp.clip(1 - qa * 1000 / get_qsat(ta[-1], ps, .95), 0, 1) * fallen; out['ground']['rain'] = fallen - back
                rps = 1 / ps; gs, gc = sc.grdsig[-1], sc.grdscp[-1]; low = lambda x: jnp.zeros_like(ta).at[-1].set(x)
                return PhysicsTendency(low(-m['drag'] * u * rps * gs), low(-m['drag'] * v * rps * gs), low((m['sh'] - LV * back) * rps * gc), low((m['ev'] + back) * rps * gs)), out

        def tall_clouds(T, q, gz, p, dp):
            """Betts and Miller's clouds, made for few layers: a parcel rises from the lowest layer, keeps its moist static energy and mixes with the air it passes.
            Gives K/s, kg/kg/s, rain kg/m2/s, which layers a raining cloud fills."""
            full = (a['fill'] - a['fill_up'] * (1 - jnp.asarray(sigma)))[:, None, None]; sat = lambda t, pr: jnp.minimum(.622 * 611.2 * jnp.exp(17.67 * (t - 273.15) / (t - 29.65)) / jnp.maximum(pr, 2e3), .2); L, cp = c.alhc, c.cpd; n = T.shape[0]; h = cp * T + gz + L * q; hp, wp = h[-1], q[-1]; up = [T[-1]]
            for k in range(n - 2, -1, -1):
                e = jnp.clip(a['mix'] * 1e-3 * (gz[k] - gz[k + 1]) / c.grav, 0, .9); hp = hp + e * (h[k] - hp); wp = wp + e * (q[k] - wp); t = T[k]
                for _ in range(4): s = sat(t, p[k]); slope = s * 17.67 * 243.5 / (t - 29.65) ** 2; t = jnp.clip(t - (cp * t + gz[k] + L * s - hp) / (cp + L * slope), 150., 330.)
                up.append(jnp.where(sat(t, p[k]) < wp, t, (hp - gz[k] - L * wp) / cp))
            up = jnp.stack(up[::-1]); gain = jnp.cumsum(((up - T) * jnp.log((p + dp / 2) / jnp.maximum(p - dp / 2, 1.))).at[-1].set(0)[::-1], 0)[::-1]; free = jnp.asarray(sigma)[:, None, None] > .15
            good = free & (up > T) & (gain > 0); good = good.at[-1].set(False); top = jnp.where(good.any(0), jnp.argmax(good, 0), n); level = jnp.arange(n)[:, None, None]
            def bring(top):
                inside = (level >= top) * dp; whole = jnp.maximum(inside.sum(0), 1.); dT, dq = (up - T) / (a['stir'] * 3600), (full * sat(up, p) - q) / (a['stir'] * 3600); return inside > 0, dT, dq, (inside * dT).sum(0) / whole, (inside * dq).sum(0) / whole, whole
            on, dT, dq, mT, mq, whole = bring(top); rains = (mq < 0) & (mT > 0) & (top < n); above = on & (level < n - 1); share = whole / jnp.maximum((above * dp).sum(0), 1.)          # what the rain sets free beyond that warms the cloud, never the air it came from
            dTd, dqd = on * dT + above * share * (-L / cp * mq - mT), on * dq; rain = jnp.where(rains, -mq * whole / c.grav, 0)
            on2, dT, dq, mT, mq, whole = bring(jnp.maximum(top, a_low)); calm = (top < n) & ~rains; return jnp.where(rains, dTd, 0) + jnp.where(calm, on2 * (dT - mT), 0), jnp.where(rains, dqd, 0) + jnp.where(calm, on2 * (dq - mq), 0), rain, rains & on
        a_low = int(np.argmax(sigma > .65))                                         # clouds that don't rain reach only this high

        class Cloud(st.SpeedyConvection):
            def augment_probe_forcing(self, forcing): return forcing.copy(slim_properties={k: jnp.ones(shape) for k in KEYS})

            def __call__(self, state, diagnostics, forcing, terrain):
                if a['coast'] or a['slope']:
                    lift = a['coast'] * 4 * terrain.fmask * (1 - terrain.fmask) + a['slope'] * jnp.clip(forcing.slim_properties['hill'] / 400, 0, 1); se = c.cpd * state.temperature + state.geopotential
                    state = state.copy(temperature=state.temperature.at[-1].add(lift))
                go, out = super().__call__(state, diagnostics, forcing, terrain)
                if a['coast'] or a['slope']: out['_convection'] = out['_convection'].copy(se=se)
                if a['stir'] > 0 and a['sea_old'] * a['land_old'] < 1:
                    ps = state.normalized_surface_pressure * c.p0; dT, dq, rain, on = tall_clouds(state.temperature, state.specific_humidity, state.geopotential, jnp.asarray(sigma)[:, None, None] * ps, jnp.asarray(dsig)[:, None, None] * ps)
                    conv, o = out['_convection'], a['sea_old'] * (1 - terrain.fmask) + a['land_old'] * terrain.fmask; s = 1 - o; top = jnp.where(on.any(0), jnp.argmax(on, 0) + 1, len(sigma) + 1); top = jnp.where(o >= 1, conv.iptop, jnp.where(o > 0, jnp.minimum(top, conv.iptop), top))
                    out['_convection'] = conv.copy(precnv=s * rain * 1000 + o * conv.precnv, cbmf=s * rain / .012 + o * conv.cbmf, qdif=o * conv.qdif, iptop=top); return PhysicsTendency(go.u_wind, go.v_wind, s * dT + o * go.temperature, s * dq + o * go.specific_humidity), out
                if a['full'] <= 0: return go, out
                mid = jnp.asarray(((sigma > .45) & (sigma < .88)) * dsig)[:, None, None]; x = jnp.clip(((out['_humidity'].rh * mid).sum(0) / mid.sum() - a['thin']) / (a['full'] - a['thin']), 0, 1)
                conv = out['_convection']; out['_convection'] = conv.copy(cbmf=conv.cbmf * x, precnv=conv.precnv * x, qdif=conv.qdif * x, iptop=jnp.where(x > .02, conv.iptop, len(sigma) + 1))
                return PhysicsTendency(go.u_wind * x, go.v_wind * x, go.temperature * x, go.specific_humidity * x), out

        class Free(st.SpeedyTermBase):
            name: ClassVar[str] = 'free_air'
            category: ClassVar[str] = 'dissipation'

            def augment_probe_forcing(self, forcing): return forcing.copy(slim_properties={k: jnp.ones(shape) for k in KEYS})

            def __call__(self, state, diagnostics, forcing, terrain):
                our = forcing.slim_properties; conv = diagnostics['_convection']; u, v, T = state.u_wind, state.v_wind, state.temperature; ps = state.normalized_surface_pressure
                sig, thick = jnp.asarray(sigma)[:, None, None], jnp.asarray(dsig)[:, None, None]; h = our['hill']; speed = jnp.sqrt(u * u + v * v + 1e-6); du = dv = jnp.zeros_like(u); dT = jnp.zeros_like(T)
                # tops of rough land
                z = state.geopotential / c.grav - terrain.orog; edge = jnp.concatenate([(z[1:] + z[:-1]) / 2, 0 * z[:1]]); roof = jnp.concatenate([2 * z[:1] - edge[:1], edge[:-1]])
                rate = a['block'] * 2e-5 * speed * jnp.clip((a['tops'] * h - edge) / (roof - edge), 0, 1); rate = rate / (1 + rate * dts); du, dv = du - rate * u, dv - rate * v
                # waves over mountains
                th = T * sig ** -c.akap; rho = c.p0 * ps * sig / (c.rd * T); dz = z[:-1] - z[1:]; N = jnp.sqrt(jnp.clip(c.grav * (th[:-1] - th[1:]) / dz / ((th[:-1] + th[1:]) / 2), 2e-5, 1e-3))
                lu, lv = (u[-2:] * thick[-2:]).sum(0) / thick[-2:].sum(0), (v[-2:] * thick[-2:]).sum(0) / thick[-2:].sum(0); low = jnp.sqrt(lu * lu + lv * lv + 1e-4); eu, ev = lu / low, lv / low
                along = jnp.maximum(u * eu + v * ev, 0); K = a['wave'] * 4e-6; tau = K * rho[-1] * N[-1] * low * jnp.minimum(4 * h * h, .5 * (low / N[-1]) ** 2); pull = [jnp.zeros_like(tau)] * len(sigma)
                for k in range(len(sigma) - 2, -1, -1):                      # from the lower layers up
                    n = N[max(k - 1, 0)]; most = K * .5 * rho[k] * along[k] ** 3 / n; new = jnp.minimum(tau, most) if k < len(sigma) - 2 else tau
                    if k == 0: new = 0 * new
                    pull[k] = jnp.minimum((tau - new) * c.grav / (c.p0 * ps * dsig[k]), .5 * along[k] / dts); tau = new
                pull = jnp.stack(pull); du, dv = du - pull * eu, dv - pull * ev
                # tall clouds stir
                top = jnp.clip(conv.iptop, 1, len(sigma)) - 1; inside = (jnp.arange(len(sigma))[:, None, None] >= top) * thick; whole = inside.sum(0); rate = a['lift'] * conv.cbmf * c.grav / (c.p0 * ps * whole); rate = jnp.where(conv.iptop <= len(sigma), rate, 0); rate = rate / (1 + rate * dts)
                du, dv = (d + (inside > 0) * rate * ((inside * w).sum(0) / whole - w) for d, w in ((du, u), (dv, v)))
                # low clouds even out the wind of the two lowest layers
                if a['knead'] > 0:
                    q = state.specific_humidity; can = c.cpd * (T[-1] - T[-2]) + state.geopotential[-1] - state.geopotential[-2] + c.alhc * (q[-1] - diagnostics['_humidity'].qsat[-2] / 1000) > 0; rate = can / (a['knead'] * 3600); m1, m2 = dsig[-1] / (dsig[-1] + dsig[-2]), dsig[-2] / (dsig[-1] + dsig[-2])
                    du = du.at[-1].add(rate * m2 * (u[-2] - u[-1])).at[-2].add(rate * m1 * (u[-1] - u[-2])); dv = dv.at[-1].add(rate * m2 * (v[-2] - v[-1])).at[-2].add(rate * m1 * (v[-1] - v[-2]))
                # the high air
                for k in range(3): dT = dT.at[k].add(a['high'] / 86400 * (our[f'high{k}'] - T[k]))
                out = dict(diagnostics); out['free'] = dict(wave=(pull * thick).sum(0) * c.p0 * ps / c.grav); return PhysicsTendency(du, dv, dT, jnp.zeros_like(T)), out

        terms = [st.SpeedyFlags(), st.SpeedyForcing(mod_radcon_params=p.mod_radcon), st.SpeedyHumidity(), Cloud(convection_params=p.convection), st.SpeedyLargeScaleCondensation(condensation_params=p.condensation),
                 st.SpeedyClouds(sw_params=p.shortwave_radiation), st.SpeedyShortwaveRadiation(sw_params=p.shortwave_radiation, mod_radcon_params=p.mod_radcon), st.SpeedyDownwardLongwaveRadiation(mod_radcon_params=p.mod_radcon),
                 Ground(), st.SpeedyUpwardLongwaveRadiation(mod_radcon_params=p.mod_radcon), st.SpeedyVerticalDiffusion(vdiff_params=p.vertical_diffusion), Free()]
        terrain = TerrainData.from_coords(self.coords, orography=jnp.asarray(self.orog, 'f4'), fmask=jnp.asarray(self.land, 'f4'), lfluxland=True, fmask_threshold=0.)
        from jcm.diffusion import DiffusionFilter
        from jcm.dycore.dinosaur.dycore import DinosaurDycore
        fade = DiffusionFilter(div_timescale=a['calm_div'] * 3600, div_order=a['calm_div_order'], vor_q_timescale=a['calm'] * 3600, vor_q_order=a['calm_order'], temp_timescale=a['calm'] * 7200, temp_order=a['calm_order'])
        core = DinosaurDycore(self.coords, terrain, float(self.dt), diffusion=fade)
        self.model = Model(core, physics=ComposablePhysics(terms=terms, checkpoint_terms=False), time_step=self.dt / 60, start_time='2001-01-01')

    # ---------------------------------------------------------------- what the air does to the ground
    def bucket(self, tree): return self.g['bucket_bare'] + (self.g['bucket_forest'] - self.g['bucket_bare']) * tree

    def _make_day(self):
        import jax, jax.numpy as jnp, jax_datetime as jdt
        from jcm.date import DateData
        from jcm.forcing import ForcingData
        g, m, dt = self.g, self.model, self.dt; steps = 86400 // dt; shape = self.coords.horizontal.nodal_shape
        base = ForcingData.zeros(shape); hill, lake, orog = (jnp.asarray(a, 'f4') for a in (self.spread, self.lake, self.orog))
        start = self.start_date; sl = jnp.asarray(np.sin(np.radians(self.grid.lat)), 'f4'); sig = jnp.asarray(self.coords.vertical.centers); import jcm.constants as c

        def step(carry, i):
            (s, ps, G), sst, ice, day = carry; t = 2 * jnp.pi * day / 365
            white = G['snow'] / (G['snow'] + g['snow_full']); full = self.bucket(G['tree']); bare = jnp.maximum(1 - G['tree'] - G['grass'], 0)
            green = g['a_forest'] * G['tree'] + g['a_grass'] * G['grass'] + g['a_desert'] * bare; snowy = g['a_snow_forest'] * G['tree'] + g['a_snow'] * (1 - G['tree'])
            green = green + lake * (g['a_sea'] - green); alb = green + white * (snowy - green)
            wet = jnp.clip(G['water'] / (g['dry'] * full), 0, 1); wet = jnp.maximum(jnp.maximum(wet, lake), white)
            rough = jnp.exp(jnp.log(g['z_bare']) * bare + jnp.log(g['z_grass']) * G['grass'] + jnp.log(g['z_forest']) * G['tree'])
            our = dict(skin=G['skin'], soil=G['soil'], ice=G['ice'], wet=wet, rough=rough, hill=hill, white=white, alb=alb); our['pass'] = 1 / (1 / g['k_soil'] + G['snow'] / g['snow_dense'] / g['k_snow'])
            for k, q in enumerate(HIGH): our[f'high{k}'] = jnp.broadcast_to(q[0] + q[1] * sl ** 2 + q[2] * sl ** 4 + (q[3] * sl + q[4] * sl ** 3) * jnp.cos(t) + (q[5] * sl + q[6] * sl ** 3) * jnp.sin(t), shape)
            F = base.copy(alb0=alb, sice_am=ice, sea_surface_temperature=sst, stl_am=G['soil'], slim_properties=our)
            s, ps = m._get_op_split_step_fn(F)(s, ps, DateData(dt=start + jdt.Timedelta(days=day, seconds=i * dt), model_step=i, dt_seconds=dt))
            o = ps['ground']; cold = o['t2l'] < 273.65; fall = o['rain'] * dt; snow = G['snow'] + jnp.where(cold, fall, 0); up = o['ev'] * dt
            offsnow = jnp.minimum(jnp.maximum(up, 0) * white, snow); snow = snow - offsnow; melt = jnp.minimum(o['melt'] * dt, snow); snow = jnp.minimum(snow - melt, 600.)
            water = jnp.maximum(G['water'] + jnp.where(cold, 0, fall) + melt - (up - offsnow), 0); run = jnp.maximum(water - full, 0)
            G = {**G, 'skin': o['skin'], 'ice': o['ice'], 'soil': G['soil'] + o['down'] * dt / g['soil_heat'], 'snow': snow, 'water': water - run}
            return ((s, ps, G), sst, ice, day), {k: o[k] for k in o if k not in ('skin', 'ice', 'down', 'melt')}

        def day(carry, sst, ice, day):
            (carry, *_), o = jax.lax.scan(step, (carry, sst, ice, day), jnp.arange(steps)); o = {k: a.mean(0) for k, a in o.items()}
            x = m.dycore.to_physics_state(carry[0]); t = x.temperature[-1]; p = x.normalized_surface_pressure * 1000
            t0 = t * (1 / .95) ** (c.rd * .0065 / c.grav); tv = jnp.clip(t0, 255, 290.5); tm = (t0 + tv) / 2 * .5 + tv * .5 + .00325 * orog       # pressure brought down to the sea the way weather services do it
            o['slp'] = p * jnp.exp(c.grav * orog / (c.rd * tm)); o['ps'] = p
            lp, lq = jnp.log(p[None] * sig[:, None, None]), jnp.log(jnp.array([850., 700.])); wv = jnp.stack([x.u_wind, x.v_wind])                                       # wind at 850 and 700 hPa, below the ground that of the lowest layer
            k = jnp.clip((lp[None] < lq[:, None, None, None]).sum(1), 1, len(sig) - 1); pick = lambda a, i: jnp.take_along_axis(a, i[:, None], axis=-3)[:, 0]
            a, b = pick(jnp.broadcast_to(lp, (2,) + lp.shape), k - 1), pick(jnp.broadcast_to(lp, (2,) + lp.shape), k); t = jnp.clip((lq[:, None, None] - a) / (b - a), 0, 1)
            o['up'] = jnp.stack([pick(jnp.broadcast_to(y, (2,) + y.shape), k - 1) * (1 - t) + pick(jnp.broadcast_to(y, (2,) + y.shape), k) * t for y in wv], 1)
            G = carry[2]; o.update(snow=G['snow'], water=G['water'], skin=G['skin'], soil=G['soil'], iceT=G['ice'])
            return carry, o, dict(u=x.u_wind, v=x.v_wind, t=x.temperature, q=x.specific_humidity, z=x.geopotential / c.grav)
        return day

    def first(self, seed=0, ground=None):
        """Air at rest and a ground guessed from latitude and height alone."""
        import jax.numpy as jnp
        lat = np.broadcast_to(self.grid.lat, self.land.shape); guess = 28 - 45 * np.sin(np.radians(lat)) ** 2 - .006 * self.orog_true; warm = np.clip((guess + 6) / 10, 0, 1)
        G = ground or dict(skin=guess + 273.15, soil=guess + 273.15, ice=np.minimum(guess, -2) + 273.15, snow=np.where(guess < -12, 400., 0.), water=40 + 0 * warm, tree=0 * warm, grass=0 * warm)      # every world begins bare; plants come where rain falls. Begun green, the Sahara keeps itself green
        s = self.model.initial_state(random_seed=seed); h = self.coords.horizontal; weigh = np.diff(self.grid.sin) / (2 * self.grid.m); one = h.to_modal(jnp.ones(self.land.shape))
        mean = (np.asarray(self.model.dycore.to_physics_state(s).normalized_surface_pressure) * 1000 * weigh).sum(); want = (AIR * np.exp(-np.maximum(self.orog, 0) / 7900) * weigh).sum(); s.log_surface_pressure = s.log_surface_pressure + one * np.log(want / mean)
        return (s, self.model.initial_physics_carry(), {k: jnp.asarray(np.array(a), 'f4') for k, a in G.items()})

    def plants(self, carry, rain, dew, warmth, keep=0.):
        """Once a year: rain and dew (what the sun could send up), mm in the year; warmth, degree-days above 5 C. What grows there?"""
        import jax.numpy as jnp
        g = self.g; m = rain / np.maximum(dew, 50.); tree = .9 * np.clip((m - g['woods'][0]) / (g['woods'][1] - g['woods'][0]), 0, 1) * np.clip((warmth - 350) / 500, 0, 1); grass = np.clip((m - g['sprout'][0]) / (g['sprout'][1] - g['sprout'][0]), 0, 1) * np.clip((warmth - 30) / 200, 0, 1) * (1 - tree)
        G = dict(carry[2]); new = {'tree': tree, 'grass': np.minimum(grass, 1 - tree)}
        for k in new: G[k] = jnp.asarray(keep * np.asarray(G[k]) + (1 - keep) * new[k], 'f4')
        return carry[:2] + (G,)

    def run(self, carry, days, first_day=0, grow=True, each=None):
        """Goes on for so many days. Returns (carry, months): months[name] is the sum over the days of every month, months['n'] how many days."""
        import jax.numpy as jnp
        M, last, year = {'n': np.zeros(12)}, None, {k: np.zeros(self.land.shape) for k in ('rain', 'dew', 'warm')}; ny = 0
        for d in range(first_day, first_day + days):
            doy = d % 365; mo = MONTH[doy]; x = doy + .5
            a = np.searchsorted(MID, x) % 12; b = (a - 1) % 12; w = ((MID[a] - x) % 365) / ((MID[a] - MID[b]) % 365); mixed = lambda s: jnp.asarray(s[b] * w + s[a] * (1 - w), 'f4')
            carry, o, full = self._day(carry, mixed(self.sst), mixed(self.ice), doy); o = {k: np.asarray(v, 'f8') for k, v in o.items()}
            o['storm2'] = (o['slp'] - last) ** 2 if last is not None else 0 * o['slp']; last = o['slp']; o.update({k + '3': np.asarray(v, 'f8') for k, v in full.items()})
            for k, v in o.items(): M.setdefault(k, np.zeros((12,) + v.shape))[mo] += v
            M['n'][mo] += 1; year['rain'] += o['rain'] * 86400; year['dew'] += o['dew'] * 86400; year['warm'] += np.maximum(o['t2l'] - 278.15, 0); ny += 1
            if grow and ny == 365: carry = self.plants(carry, *(year[k] for k in ('rain', 'dew', 'warm'))); year = {k: 0 * v for k, v in year.items()}; ny = 0
            if each: each(d, o, carry)
            if not np.isfinite(o['slp']).all(): raise FloatingPointError(f'the air broke on day {d}')
        return carry, M
