"""Are the pieces the same on Linux and Windows? same.py LAND [X Z MANY]: needs ziglang and wine"""
import os, struct, subprocess, sys, tempfile
from maker import opened
here = os.path.dirname(os.path.abspath(__file__)); land = sys.argv[1]; at = sys.argv[2:5] or ["2398", "4790", "7"]; w = tempfile.mkdtemp()
T = opened(land)
with open(w + "/land.raw", "wb") as f:
    for k in sorted(T): f.write(struct.pack("<2i", k, len(T[k])) + T[k])
F = "-std=c++17 -ffp-contract=off -fno-math-errno -mcpu=x86_64_v2 -O3".split()
b = [subprocess.Popen([sys.executable, "-m", "ziglang", "c++", "-target", t, *F, "maker.cpp", "distance.cpp", "plain.cpp", "same.cpp", "-o", w + o], cwd=here + "/maker") for t, o in (("x86_64-linux-gnu.2.28", "/same"), ("x86_64-windows-gnu", "/same.exe"))]
assert not any([p.wait() for p in b])
env = dict(HOME=os.environ["HOME"], PATH=os.environ["PATH"], WINEDEBUG="-all", WINEPREFIX=w + "/wine")
a = subprocess.run([w + "/same", "land.raw", *at], cwd=w, capture_output=True, text=True); c = subprocess.run(["wine", "same.exe", "land.raw", *at], cwd=w, env=env, capture_output=True, text=True)
p, q = a.stdout.split("\n"), c.stdout.replace("\r", "").split("\n")
print(len(p) - 1, "pieces, equal:", p == q, "; Linux", a.stderr.strip(), "; Windows", c.stderr.strip().split("\n")[-1]); sys.exit(p != q)
