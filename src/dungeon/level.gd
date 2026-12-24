class_name Level extends Node3D
## 依 Dungeon 資料擺放牆、柱、場景物與燈光。同類網格依 24 公尺區塊合批成 MultiMesh。
var D: Dungeon
var fires: Array[Dictionary] = []   # {p, light, part}
var chests: Array[Dictionary] = []
var shrine := {}
var _batch := {}
const SOLID := {column = .72, column_broken = .75, brazier = .45, grave1 = .5, grave2 = .4, tomb = .85, statue = .85, rubble = .6, urn = .25, tree = .4, chest = .6}

func _init(d: Dungeon) -> void: D = d

func prop(n: String, p: Vector2, a := 0.0, s := 1.0, solid := true, y := 0.0) -> bool:
	if solid and SOLID.has(n) and D.on_trunk(p, (1.3 if n == "tomb" else SOLID[n]) * s): return false
	var k := [n, floori(p.x / 24), floori(p.y / 24)]
	if not _batch.has(k): _batch[k] = []
	_batch[k].append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * s), Vector3(p.x, y, p.y)))
	if solid and SOLID.has(n):
		if n == "tomb": for o in [-.75, 0.0, .75]: D.add_solid(p + Vector2(sin(a), cos(a)) * o * s, .75 * s)
		else: D.add_solid(p, SOLID[n] * s)
	return true

func build(fx: Fx) -> void:
	var r := D.rng; var C := float(Dungeon.C); var N := Dungeon.N
	for z in N: for x in N:
		if D.is_floor(x, z):
			var o := Vector2(x, z) * C
			if not D.is_floor(x, z - 1): _wall(o + Vector2(2, 0), 0, r)
			if not D.is_floor(x - 1, z): _wall(o + Vector2(0, 2), PI / 2, r)
			if not D.is_floor(x, z + 1): prop("wall_low", o + Vector2(2, 4), PI)
			if not D.is_floor(x + 1, z): prop("wall_low", o + Vector2(4, 2), -PI / 2)
	# 高牆轉角與端點立柱，遮住接縫
	for z in range(1, N): for x in range(1, N):
		var a := D.is_floor(x - 1, z - 1); var b := D.is_floor(x, z - 1); var c := D.is_floor(x - 1, z); var d := D.is_floor(x, z)
		var tall := (d and not b) or (d and not c) or (c and not a) or (b and not a)
		if tall and not ((a == b and c == d) or (a == c and b == d)): prop("column", Vector2(x, z) * C, 0, 1, true)
	for i in D.rooms.size(): _dress(D.rooms[i], r)
	# 走廊火盆與碎骨
	var last := Vector2(-99, -99)
	for z in N: for x in N:
		if D.zone[z * N + x] == 1:
			var p := Vector2(x, z) * C + Vector2(2, 2)
			if p.distance_to(last) > 13 and not D.is_floor(x, z - 1): last = p; _fire(p + Vector2(0, -1.4))
			elif r.randf() < .3: prop(["bones", "rubble"][r.randi() % 2], p + Vector2(r.randf_range(-1.5, 1.5), r.randf_range(-1.5, 1.5)), r.randf() * TAU, .8, false)
	# 場外枯樹、亂石剪影
	for i in 420:
		var p := Vector2(r.randf_range(-6, Dungeon.W + 6), r.randf_range(-6, Dungeon.W + 6)); var ok := true
		for dz in range(-1, 2): for dx in range(-1, 2): if D.open_at(p + Vector2(dx, dz) * 2.6): ok = false
		if ok: prop(["tree", "tree", "rubble", "grave1", "grave2"][r.randi() % 5], p, r.randf() * TAU, r.randf_range(.9, 1.7), false, -.5)
	_floor()
	for k in _batch:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = MeshLib.get_mesh(k[0]); mm.instance_count = _batch[k].size()
		for i in mm.instance_count: mm.set_instance_transform(i, _batch[k][i])
		var m := MultiMeshInstance3D.new(); m.multimesh = mm; add_child(m)
		if k[0] in ["bones", "candles"]: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for f in fires:
		var l := OmniLight3D.new(); l.light_color = Color(1, .47, .17); l.omni_range = 11; l.omni_attenuation = 1.25; l.light_energy = 5; l.light_volumetric_fog_energy = 1.6; l.position = Vector3(f.p.x, 2.3, f.p.y); l.light_specular = .6
		l.distance_fade_enabled = true; l.distance_fade_begin = 34; l.distance_fade_length = 8; add_child(l); f.light = l
		var g := fx.emitter("flame"); g.position = Vector3(f.p.x, 1.25, f.p.y); add_child(g); f.part = g
	D.finish()

func _wall(p: Vector2, a: float, r: RandomNumberGenerator) -> void:
	prop("wall_arch" if r.randf() < .32 else "wall", p, a)
	if r.randf() < .13: prop("banner", p, a, 1, false)
func _fire(p: Vector2) -> void: if prop("brazier", p, D.rng.randf() * TAU): fires.append({p = p})
func _chest(p: Vector2, a: float, bonus := 0) -> Dictionary:
	D.add_solid(p, .6); var n := Node3D.new(); n.position = Vector3(p.x, 0, p.y); n.rotation.y = a; add_child(n)
	var b := MeshInstance3D.new(); b.mesh = MeshLib.get_mesh("chest", false, "", "lid"); n.add_child(b)
	var h := Node3D.new(); h.position = Vector3(0, .49, -.35); n.add_child(h); var l := MeshInstance3D.new(); l.mesh = MeshLib.get_mesh("chest", false, "lid"); l.position = -h.position; h.add_child(l)
	var c := {p = p, node = n, lid = h, open = false, bonus = bonus, locked = bonus > 0}; chests.append(c); return c

## 挑一面沒有通道穿過的高牆（北或西），回傳牆面中心、法線、切線；都不行則回傳空
func _back(q: Rect2i, half: float) -> Dictionary:
	var c := (Vector2(q.position) + Vector2(q.size) * .5) * 4.0
	for w in [{p = Vector2(c.x, q.position.y * 4.0), n = Vector2(0, 1), s = Vector2(1, 0), a = 0.0}, {p = Vector2(q.position.x * 4.0, c.y), n = Vector2(1, 0), s = Vector2(0, 1), a = PI / 2}]:
		if not D.trunk.keys().any(func(k): var v: Vector2 = (Vector2(k) + Vector2(.5, .5)) * 4.0 - w.p; return absf(v.dot(w.s)) < half + 2.0 and absf(v.dot(w.n)) < 5.0): return w
	return {}

func _dress(R: Dictionary, r: RandomNumberGenerator) -> void:
	var q: Rect2i = R.rect; var o := Vector2(q.position) * 4.0; var s := Vector2(q.size) * 4.0; var c: Vector2 = R.c
	var is_free := func(p: Vector2) -> bool: return D.resolve(p, 1.0).distance_to(p) < .05
	var scatter := func(n: String, k: int, rad := 1.4, solid := true, lo := 1.0, hi := 1.0):
		for i in k:
			var p := D.free_spot(q, rad, rad + .3)
			if p.distance_to(c) > 2.6: prop(n, p, r.randf() * TAU, r.randf_range(lo, hi), solid)
	match R.theme:
		"boss":
			var w := _back(q, 8.5)
			if w: prop("rose", w.p + w.n * .75, w.a, 1, false); prop("altar", w.p + w.n * 3.9, w.a, 1, false)
			if w: for i in range(-3, 4): D.add_solid(w.p + w.n * 3.6 + w.s * i * 1.3, 2.1)
			for x in [-10.0, 10.0]:
				for z in [-9.0, -3.0, 3.0, 9.0]: prop("column", c + Vector2(x, z))
				_fire(c + Vector2(x * .72, -8.5)); _fire(c + Vector2(x * .72, 9.5))
			R.dirt = -.1; scatter.call("candles", 14, .8, false); scatter.call("bones", 14, .8, false)
			return
		"start":
			var w := _back(q, 5.0)
			if w: prop("portal", w.p + w.n * 2.2, w.a, .85, false); D.add_solid(w.p + w.n * 2.0, 1.6); _fire(w.p + w.n * 2.6 + w.s * 4); _fire(w.p + w.n * 2.6 - w.s * 4)
			scatter.call("grave1", 4); scatter.call("tree", 2, 2.0, true, .9, 1.2); R.dirt = .25
		"yard":
			for z in range(int(o.y) + 4, int(o.y + s.y) - 2, 4): for x in range(int(o.x) + 3, int(o.x + s.x) - 2, 3):
				var p := Vector2(x + r.randf_range(-.5, .5), z + r.randf_range(-.5, .5))
				if r.randf() < .42 and p.distance_to(c) > 3.2 and is_free.call(p): prop(["grave1", "grave2"][r.randi() % 2], p, r.randf_range(-.25, .25), r.randf_range(.9, 1.15))
			scatter.call("tree", 3, 1.8, true, .9, 1.35); scatter.call("rubble", 3); R.dirt = .34
		"hall":
			for x in range(1, q.size.x): for z in range(1, q.size.y):
				if x % 2 == 1 and z % 2 == 1 and Vector2(x, z) * 4.0 + o != c: prop("column_broken" if r.randf() < .35 else "column", o + Vector2(x, z) * 4.0, r.randf() * TAU if r.randf() < .3 else 0.0)
			prop("statue", c); scatter.call("rubble", 4); R.dirt = -.12
		"crypt":
			for x in range(int(o.x) + 4, int(o.x + s.x) - 2, 5): for z in [o.y + 4.0, o.y + s.y - 4.0]:
				if is_free.call(Vector2(x, z)): prop("tomb", Vector2(x, z), r.randf_range(-.1, .1))
			scatter.call("urn", 8, .7, true, .8, 1.3); R.dirt = -.05
		"ritual":
			shrine = {p = c, state = 0, room = q}; prop("candles", c + Vector2(1.6, 0), 0, 1.2, false); prop("candles", c + Vector2(-1.6, .4), 2, 1.2, false); prop("candles", c + Vector2(.2, -1.7), 4, 1.2, false)
			for i in 4: prop("statue", c + Vector2(cos(i * PI / 2 + PI / 4), sin(i * PI / 2 + PI / 4)) * minf(s.x, s.y) * .42, -i * PI / 2 - PI * .75, .8)
			var w := _back(q, 2.6); shrine.chest = _chest(w.p + w.n * 2.2, w.a, 2) if w else _chest(c + Vector2(3, -3), PI / 4, 2); R.dirt = -.1
	var want := fires.size() + (3 if s.x > 18 else 2)
	for k in 12: if fires.size() < want: _fire(D.free_spot(q, 1.2, 2.2))
	scatter.call("candles", 5, .8, false); scatter.call("bones", 6, .8, false, .9, 1.2); scatter.call("rubble", 2)
	if R.theme != "ritual" and R.theme != "start" and r.randf() < .75:
		for k in 12:
			var p := D.free_spot(q, 1.2, 2.0)
			if not D.on_trunk(p, .6): _chest(p, r.randf_range(-.5, .5)); break

func _floor() -> void:
	var N := Dungeon.N; var cells: Array[Vector2i] = []
	for z in N: for x in N: if D.is_floor(x, z): cells.append(Vector2i(x, z))
	var pm := PlaneMesh.new(); pm.size = Vector2(4, 4); pm.material = MeshLib.material("ground")
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = pm; mm.instance_count = cells.size()
	for i in cells.size():
		var c := cells[i]; var z := D.zone[c.y * N + c.x]; mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(c.x * 4 + 2, 0, c.y * 4 + 2)))
		mm.set_instance_color(i, Color((D.rooms[z - 2].get("dirt", 0.0) if z >= 2 else .04) * .5 + .5, 0, 0))
	var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
	var g := PlaneMesh.new(); g.size = Vector2(4, 4); g.material = MeshLib.material("ground"); var m2 := MultiMesh.new(); m2.transform_format = MultiMesh.TRANSFORM_3D; m2.use_colors = true; m2.mesh = g; m2.instance_count = 1
	m2.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(60, 1, 60)), Vector3(N * 2, -.55, N * 2))); m2.set_instance_color(0, Color(1, 0, 0)); var o := MultiMeshInstance3D.new(); o.multimesh = m2; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o)

func tick(dt: float, t: float, eye: Vector2) -> void:
	for i in fires.size():
		var f := fires[i]; f.light.light_energy = 5.0 + 1.1 * sin(t * 11.0 + i * 3) + .7 * sin(t * 23.0 + i); var n: bool = f.p.distance_to(eye) < 26
		if f.part.emitting != n: f.part.emitting = n
	for c in chests: if c.open and c.lid.rotation.x > -1.9: c.lid.rotation.x = move_toward(c.lid.rotation.x, -1.9, dt * 5)
