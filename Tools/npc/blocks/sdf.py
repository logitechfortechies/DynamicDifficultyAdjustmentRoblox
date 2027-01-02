# sdf.py - organic shapes for the infected: smooth unions of limbs on a voxel grid, marching cubes, skin detail, then a light mesh with baked maps
import numpy as np
from skimage import measure
rng = np.random.default_rng(7)
MAT = { None: (0, 0, 0), 'k': (1, 0, 0), 'b': (0, 1, 0), 'r': (0, 0, 1), 'd': (0.6, 0, 0.7) }

class Field:
    """signed distance field in a box lo..hi with cell size h"""
    def __init__(s, lo, hi, h):
        s.lo, s.h = np.array(lo, float), h
        n = np.ceil((np.array(hi, float) - s.lo) / h).astype(int) + 1
        ax = [s.lo[i] + np.arange(n[i]) * h for i in range(3)]
        s.X, s.Y, s.Z = np.meshgrid(*ax, indexing='ij'); s.X = s.X.astype(np.float32); s.Y = s.Y.astype(np.float32); s.Z = s.Z.astype(np.float32)
        s.d = np.full(s.X.shape, 1e3, np.float32); s.m = np.zeros(s.X.shape + (3,), np.float32) # how much Kegare, bone, raw flesh
    def capsule(s, a, b, r0, r1=None, sq=(1, 1, 1)):
        a, b = np.array(a, float), np.array(b, float); r1 = r0 if r1 is None else r1
        sx, sy, sz = sq
        A, Bv = a / sq, b / sq; ab = Bv - A; L = max(float(ab @ ab), 1e-9)
        px, py, pz = s.X / sx - A[0], s.Y / sy - A[1], s.Z / sz - A[2]
        t = np.clip((px * ab[0] + py * ab[1] + pz * ab[2]) / L, 0, 1)
        return (np.sqrt((px - ab[0] * t) ** 2 + (py - ab[1] * t) ** 2 + (pz - ab[2] * t) ** 2) - (r0 + (r1 - r0) * t)) * min(sq)
    def ell(s, c, r, R=None):
        px, py, pz = s.X - c[0], s.Y - c[1], s.Z - c[2]
        if R is not None: px, py, pz = (R[0][0] * px + R[1][0] * py + R[2][0] * pz, R[0][1] * px + R[1][1] * py + R[2][1] * pz, R[0][2] * px + R[1][2] * py + R[2][2] * pz)
        k0 = np.sqrt((px / r[0]) ** 2 + (py / r[1]) ** 2 + (pz / r[2]) ** 2); k1 = np.sqrt((px / r[0] ** 2) ** 2 + (py / r[1] ** 2) ** 2 + (pz / r[2] ** 2) ** 2)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)
    def frame(s, c, R=None):
        px, py, pz = s.X - c[0], s.Y - c[1], s.Z - c[2]
        if R is not None: px, py, pz = (R[0][0] * px + R[1][0] * py + R[2][0] * pz, R[0][1] * px + R[1][1] * py + R[2][1] * pz, R[0][2] * px + R[1][2] * py + R[2][2] * pz)
        return px, py, pz
    def box(s, c, half, r=0.06, R=None, taper=0.0):
        """rounded block. taper: how much narrower the bottom is"""
        px, py, pz = s.frame(c, R); f = 1 - taper * np.clip((half[1] - py) / (2 * half[1]), 0, 1)
        qx, qy, qz = np.abs(px) - half[0] * f + r, np.abs(py) - half[1] + r, np.abs(pz) - half[2] * f + r
        return np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2 + np.maximum(qz, 0) ** 2) + np.minimum(np.maximum(qx, np.maximum(qy, qz)), 0) - r
    def drum(s, c, rad, hh, r=0.2, R=None, sz=1.0):
        """the Roblox head: a short upright cylinder with soft edges"""
        px, py, pz = s.frame(c, R); a = np.sqrt(px ** 2 + (pz / sz) ** 2) - rad + r; b = np.abs(py) - hh + r
        return np.minimum(np.maximum(a, b), 0) + np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) - r
    def bar(s, a, b, w, t, r=0.02, up=(0, 1, 0), tip=1.0):
        """a square stick from a to b, w wide, t thick; tip = size at the end"""
        a, b = np.array(a, float), np.array(b, float); y = b - a; L = np.linalg.norm(y); y = y / L; z = np.cross(up, y)
        if np.linalg.norm(z) < 1e-3: z = np.cross((0, 0, 1), y)
        z = z / np.linalg.norm(z); x = np.cross(y, z); R = np.array((x, y, z)).T; px, py, pz = s.frame((a + b) / 2, R)
        f = 1 - (1 - tip) * np.clip((py + L / 2) / L, 0, 1); qx, qy, qz = np.abs(px) - w / 2 * f + r, np.abs(py) - L / 2 + r, np.abs(pz) - t / 2 * f + r
        return np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2 + np.maximum(qz, 0) ** 2) + np.minimum(np.maximum(qx, np.maximum(qy, qz)), 0) - r
    def add(s, d, k=0.06, mat=None):
        mat = np.array(MAT[mat], np.float32)
        t = np.clip(0.5 + 0.5 * (s.d - d) / max(k, 1e-4), 0, 1)
        s.d = s.d * (1 - t) + d * t - k * t * (1 - t); s.m = s.m * (1 - t[..., None]) + mat * t[..., None]
    def cut(s, d, k=0.04, mat=None):
        t = np.clip(0.5 - 0.5 * (s.d + d) / k, 0, 1)
        s.d = s.d * (1 - t) - d * t + k * t * (1 - t)
        if mat is not None: s.m = s.m * (1 - t[..., None]) + np.array(MAT[mat], np.float32) * t[..., None]
    def tube(s, pts, rs, k=0.05, mat=None, sq=(1, 1, 1)):
        for i in range(len(pts) - 1): s.add(s.capsule(pts[i], pts[i + 1], rs[i], rs[i + 1], sq), k, mat)
    def noise(s, freq, seed=0, octaves=3):
        """cheap value noise on the grid"""
        from scipy.ndimage import zoom
        out = np.zeros(s.X.shape, np.float32); amp = 1.0; tot = 0
        g = np.random.default_rng(seed)
        ext = np.array(s.X.shape) * s.h
        for o in range(octaves):
            n = np.maximum(np.ceil(ext * freq).astype(int) + 3, 4)
            lat = g.random(n).astype(np.float32) * 2 - 1
            z = zoom(lat, [s.X.shape[i] / (n[i] - 2) for i in range(3)], order=1)[:s.X.shape[0], :s.X.shape[1], :s.X.shape[2]]
            pad = [(0, max(0, s.X.shape[i] - z.shape[i])) for i in range(3)]; z = np.pad(z, pad, mode='edge')
            out += amp * z; tot += amp; amp *= 0.5; freq *= 2.1
        return out / tot
    def mesh(s):
        v, f, n, _ = measure.marching_cubes(s.d, 0.0, spacing=(s.h,) * 3)
        from scipy.ndimage import map_coordinates
        m = np.stack([map_coordinates(s.m[..., i], (v / s.h).T, order=1) for i in range(3)], 1)
        # light that reaches the spot, read from the field along the normal
        nn = -n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
        g = np.stack([map_coordinates(x, (v / s.h).T, order=1) for x in np.gradient(s.d, s.h)], 1); g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6)
        ao = np.zeros(len(v), np.float32)
        for i, q in enumerate((0.03, 0.07, 0.14, 0.26)): ao += np.maximum(0, q - map_coordinates(s.d, ((v + g * q) / s.h).T, order=1, mode='nearest')) / q * (0.34, 0.3, 0.24, 0.2)[i]
        edge = np.zeros(len(v), np.float32)
        for q in (0.018, 0.035): edge += np.clip((map_coordinates(s.d, ((v + g * q) / s.h).T, order=1, mode='nearest') - q * 0.0) / q - 1, -1, 1)
        cav = np.clip((0.025 + map_coordinates(s.d, ((v - g * 0.025) / s.h).T, order=1, mode='nearest')) / 0.025, -1, 1)
        return dict(v=v + s.lo, f=f, m=np.clip(m, 0, 1), ao=np.clip(1 - ao, 0, 1), cav=cav, n=g)
