"""把環境遮蔽烘焙進 GLB 的 COLOR_0（灰階）。用法：python3 tools/bake_ao.py model.glb
做法：全模型體素化後，自每個頂點朝半球 24 個方向步進，累計被佔據的比例。"""
import sys, json, struct, numpy as np
H = .02; DIRS = 24; STEPS = 9                                   # 體素 2cm，射程約 18cm
path = sys.argv[1]; raw = open(path, 'rb').read(); n = struct.unpack('<I', raw[12:16])[0]
J = json.loads(raw[20:20+n]); B = bytearray(raw[28+n:]); A = J['accessors']; V = J['bufferViews']
def read(i):
    a = A[i]; v = V[a['bufferView']]; t = {5126: 'f4', 5125: 'u4', 5123: 'u2', 5121: 'u1'}[a['componentType']]
    c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); w = np.dtype(t).itemsize * c; s = v.get('byteStride', w)
    b = np.frombuffer(B, 'u1', count=s * (a['count'] - 1) + w, offset=o); ix = np.arange(a['count'])[:, None] * s + np.arange(w)
    return b[ix].copy().view('<' + t).reshape(-1, c)
def mat(nd):
    if 'matrix' in nd: return np.array(nd['matrix'], float).reshape(4, 4).T
    M = np.eye(4); x, y, z, w = nd.get('rotation', [0, 0, 0, 1])
    M[:3, :3] = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]]) * np.array(nd.get('scale', [1, 1, 1])); M[:3, 3] = nd.get('translation', [0, 0, 0]); return M
use = []                                                        # (primitive, 世界座標頂點, 法線, 索引)
def walk(i, M):
    nd = J['nodes'][i]; M = M @ mat(nd)
    if 'mesh' in nd:
        for pr in J['meshes'][nd['mesh']]['primitives']:
            p = read(pr['attributes']['POSITION']) @ M[:3, :3].T + M[:3, 3]; q = read(pr['attributes']['NORMAL']) @ np.linalg.inv(M[:3, :3]); q /= np.linalg.norm(q, axis=1, keepdims=True) + 1e-9
            use.append((pr, p, q, read(pr['indices']).ravel() if 'indices' in pr else np.arange(len(p))))
    for c in nd.get('children', []): walk(c, M)
for r in J['scenes'][J.get('scene', 0)]['nodes']: walk(r, np.eye(4))
rng = np.random.default_rng(1); pts = []
for pr, p, q, ix in use:
    t = p[ix.reshape(-1, 3).astype(int)]; ar = np.linalg.norm(np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0]), axis=1) / 2
    k = rng.poisson(ar / H**2 * 5) ; f = np.repeat(np.arange(len(t)), k); u = rng.random((len(f), 2)); m = u.sum(1) > 1; u[m] = 1 - u[m]
    pts.append(t[f, 0] + (t[f, 1]-t[f, 0]) * u[:, :1] + (t[f, 2]-t[f, 0]) * u[:, 1:])
P = np.vstack(pts); lo = P.min(0) - H * 12; dim = ((P.max(0) - lo) / H).astype(int) + 14; G = np.zeros(dim, bool); G[tuple(((P - lo) / H).astype(int).T)] = True
i = np.arange(DIRS) + .5; ph = np.arccos(1 - 2 * i / DIRS); th = np.pi * (1 + 5**.5) * i; D = np.stack([np.cos(th) * np.sin(ph), np.sin(th) * np.sin(ph), np.cos(ph)], 1)
out = {}
for pr, p, q, ix in use:
    occ = np.zeros(len(p)); wt = np.zeros(len(p))
    for d in D:
        c = np.clip(q @ d, 0, None); hit = np.zeros(len(p))
        for s in range(2, STEPS + 1):
            g = np.clip(((p + q * H * .9 + d * H * s - lo) / H).astype(int), 0, dim - 1); hit = np.maximum(hit, G[tuple(g.T)] * (1 - (s - 2) / STEPS))
        occ += hit * c; wt += c
    out.setdefault(id(pr), (pr, []))[1].append(1 - occ / np.maximum(wt, 1e-6))
for pr, l in out.values():
    ao = np.clip(np.mean(l, 0), 0, 1).astype('<f4'); c = np.repeat(ao[:, None], 4, 1); c[:, 3] = 1; B += b'\0' * (-len(B) % 4)
    V.append({'buffer': 0, 'byteOffset': len(B), 'byteLength': c.nbytes}); B += c.tobytes(); A.append({'bufferView': len(V)-1, 'componentType': 5126, 'count': len(c), 'type': 'VEC4'}); pr['attributes']['COLOR_0'] = len(A) - 1
B += b'\0' * (-len(B) % 4); J['buffers'][0]['byteLength'] = len(B); j = json.dumps(J, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(B)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(B), b'BIN\0') + B)
print(f"  {sum(len(u[3]) for u in use)//3} tris, {sum(len(u[1]) for u in use)} verts, AO {np.concatenate([np.mean(l,0) for _,l in out.values()]).mean():.2f}")
