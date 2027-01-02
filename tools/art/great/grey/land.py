#!/usr/bin/env python3
"""The sixteen pieces of a made land as one table for places.py and pack.py.   land.py TOOLS_WORLD LAND_FOLDER OUT.npz   (TOOLS_WORLD: tools/world of claude/project-thread-f31gnt)"""
import sys
import numpy as np
sys.path.insert(0, sys.argv[1])
from ground_way import land
f = land(sys.argv[2]); np.savez(sys.argv[3], **{k: f[k] for k in ('z', 'water', 'flow', 'damp')})
