"""What lies on made ground: soil, damp, sun and the rest (the laws are those of steps/s7_piece), and a picture of it.

    dress(w, row, col, f, seed)         puts the tables of TOP into f, each as big as f['z']
    bare(f, t)                          a picture of the naked ground in its own colours, and beside it how damp it is"""
import numpy as np

#          how it is kept, times what; what it is
TOP = dict(kind=('u1', 1), damp=('u1', 250), lack=('f2', 1), sun=('u1', 100), heat=('f2', 1), cold=('u1', 50), wind=('u1', 20), deep=('u1', 80), above=('f2', 1))
WHICH = ('kind',)                                               # numbers that stand for something: never mixed


def dress(w, row, col, f, seed=7):
    """soil and damp for ground that ground.finish has given. Needs the world's heat and rain; without them it does nothing and says so"""
    lacks = [k for k in ('temp', 'rain', 'height') if not w.has(k)]
    if lacks: print('no soil and damp: this world has no ' + ', '.join(lacks)); return f
    from steps.s7_piece import lay
    f.update(lay(w, row, col, f['z'], f['dx'], water=f['water'], bare=f['bare'], depth=f['soil'], floor=f['floor'], X=f['X'], Z=f['Z'], rock=f['rock'], seed=seed)); return f


def bare(f, ready=None):
    from ground_look import colours, picture
    from steps.s7_piece import colours as earth
    c, _ = ready or colours(f); c = np.moveaxis(c, 0, -1); wet = (np.isfinite(f['water']) & (f['water'] > f['z']))[..., None]; d = np.asarray(f['damp'])[..., None]
    a, b = np.where(wet, c, c / .5 * earth(f)), np.where(wet, c, c / .62 * ((1 - d) * np.array([.85, .72, .45]) + d * np.array([.10, .36, .45]))); return picture(np.concatenate([a, np.ones((len(a), 16, 3)), b], 1))
