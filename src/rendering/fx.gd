class_name Fx extends Node3D
## 特效池：粒子、地面圖形、光源、投射物外觀、震動。
const FIRE := Color(1, .42, .1)
const ICE := Color(.35, .68, 1)
## n 數量, c 顏色, c2 尾色, v 速度, g 重力, s 尺寸, l 壽命, e 亮度, up 向上比例, er 侵蝕, mix 一般混色, sh 發射半徑
const P := {
	blood = {n = 14, c = Color(.3, .008, .006), c2 = Color(.1, .002, .002), v = [2, 6], g = 13, s = .2, l = .65, e = 1.0, up = .5, er = .3, mix = true, sh = .15},
	bone = {n = 10, c = Color(.42, .36, .27), c2 = Color(.2, .17, .13), v = [2, 6], g = 14, s = .13, l = .7, e = 1.0, up = .5, er = 0.0, mix = true, sh = .15},
	chunk = {n = 12, c = Color(.2, .17, .14), c2 = Color(.09, .07, .06), v = [4, 9], g = 17, s = .3, l = .85, e = 1.0, up = .6, er = 0.0, mix = true, sh = .2},
	spark = {n = 9, c = Color(1, .7, .32), c2 = Color(1, .25, .05), v = [3, 9], g = 8, s = .07, l = .35, e = 5.0, up = .3, er = 0.0, mix = false, sh = .1},
	fire = {n = 34, c = Color(1, .5, .14), c2 = Color(.8, .08, .02), v = [2, 8], g = 1, s = .95, l = .6, e = 1.7, up = .55, er = 1.0, mix = false, sh = .5},
	ember = {n = 26, c = Color(1, .6, .2), c2 = Color(1, .2, .03), v = [3, 10], g = 7, s = .09, l = .95, e = 6.0, up = .8, er = 0.0, mix = false, sh = .4},
	smoke = {n = 14, c = Color(.075, .068, .065, .55), c2 = Color(.03, .03, .03), v = [1, 3.5], g = -1, s = 1.9, l = 1.3, e = 1.0, up = .5, er = 1.0, mix = true, sh = .7},
	dust = {n = 24, c = Color(.13, .11, .095, .6), c2 = Color(.07, .06, .05), v = [2, 6.5], g = 2, s = 1.1, l = .9, e = 1.0, up = .15, er = 1.0, mix = true, sh = .6},
	ice = {n = 60, c = Color(.5, .8, 1), c2 = Color(.1, .3, .9), v = [5, 13], g = 2, s = .5, l = .6, e = 2.2, up = .1, er = 1.0, mix = false, sh = .3},
	shard = {n = 26, c = Color(.7, .9, 1), c2 = Color(.2, .5, 1), v = [4, 12], g = 9, s = .1, l = .8, e = 3.0, up = .35, er = 0.0, mix = false, sh = .3},
	holy = {n = 50, c = Color(1, .75, .35), c2 = Color(1, .45, .1), v = [2, 8], g = -2, s = .13, l = 1.2, e = 4.0, up = 1.0, er = 0.0, mix = false, sh = .8},
	heal = {n = 22, c = Color(1, .16, .1), c2 = Color(.7, .02, .02), v = [1, 3], g = -3, s = .13, l = .9, e = 4.0, up = 1.0, er = 0.0, mix = false, sh = .5}}
var _pool := {}
var _next := {}
var _live: Array[Dictionary] = []
var _lights: Array[Dictionary] = []
var _li := 0
var _stains: Array[MeshInstance3D] = []
var _si := 0
var _flat := {}
var _noise: NoiseTexture2D
var _quad := PlaneMesh.new()
var _arc: ArrayMesh
var shake := 0.0

func _init() -> void:
	_noise = NoiseTexture2D.new(); _noise.seamless = true; _noise.width = 256; _noise.height = 256; var f := FastNoiseLite.new(); f.frequency = .018; f.fractal_octaves = 4; _noise.noise = f
	_quad.size = Vector2(2, 2); _arc = _make_arc()
	for i in 4: var l := OmniLight3D.new(); l.omni_range = 11; l.light_energy = 0; l.visible = false; l.light_volumetric_fog_energy = 1.0; add_child(l); _lights.append({l = l, e = 0.0})
	for i in 48:
		var m := MeshInstance3D.new(); m.mesh = _quad; m.visible = false; m.material_override = _stain_mat(); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); _stains.append(m)
	for k in P: _pool[k] = []; _next[k] = 0

var _sm: StandardMaterial3D
func _stain_mat() -> StandardMaterial3D:
	if not _sm:
		_sm = StandardMaterial3D.new(); _sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _sm.albedo_color = Color(.17, .012, .01, .9); _sm.roughness = .22; _sm.render_priority = -1
		var im := Image.create(128, 128, false, Image.FORMAT_RGBA8); var n := FastNoiseLite.new(); n.frequency = .035; n.seed = 5
		for y in 128: for x in 128:
			var d := Vector2(x - 64, y - 64).length() / 64.0; im.set_pixel(x, y, Color(1, 1, 1, smoothstep(.42, .55, 1.0 - d + n.get_noise_2d(x, y) * .55)))
		_sm.albedo_texture = ImageTexture.create_from_image(im)
	return _sm

func _make_arc() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 36
	for i in n + 1:
		var a := lerpf(1.35, -1.35, float(i) / n)
		for r in [.32, 1.0]: st.set_uv(Vector2(float(i) / n, (r - .32) / .68)); st.add_vertex(Vector3(sin(a) * r, 0, cos(a) * r))
	for i in n: for k in [0, 1, 2, 1, 3, 2]: st.add_index(i * 2 + k)
	return st.commit()

func flat(mode: int) -> ShaderMaterial:
	if not _flat.has(mode): var m := ShaderMaterial.new(); m.shader = load("res://shaders/flat.gdshader"); m.set_shader_parameter("mode", mode); _flat[mode] = m
	return _flat[mode]

func emitter(kind: String) -> GPUParticles3D:
	var flame := kind == "flame"; var d: Dictionary = P.fire.duplicate() if flame else P[kind]
	if flame: d.merge({n = 22, v = [.7, 2.0], g = -2.2, s = .5, l = .7, up = 1.0, sh = .2, e = .95}, true)
	var g := GPUParticles3D.new(); g.amount = d.n; g.lifetime = d.l; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.visibility_aabb = AABB(Vector3(-9, -3, -9), Vector3(18, 12, 18))
	if not flame: g.one_shot = true; g.explosiveness = .96; g.emitting = false
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = d.sh; m.direction = Vector3.UP; m.spread = 14.0 if flame else lerpf(180, 55, d.up)
	if d.up < .2: m.flatness = .85; m.direction = Vector3(1, .12, 0); m.spread = 180
	m.initial_velocity_min = d.v[0]; m.initial_velocity_max = d.v[1]; m.gravity = Vector3(0, -d.g, 0); m.damping_min = 1; m.damping_max = 3; m.angle_min = -180; m.angle_max = 180
	m.scale_min = d.s * .55; m.scale_max = d.s * 1.25; m.lifetime_randomness = .4
	var cu := Curve.new(); cu.add_point(Vector2(0, .55)); cu.add_point(Vector2(.25, 1)); cu.add_point(Vector2(1, .5 if d.er < .5 else .8)); var ct := CurveTexture.new(); ct.curve = cu; m.scale_curve = ct
	var gr := Gradient.new(); var c2: Color = d.c2; gr.set_color(0, d.c); gr.set_color(1, Color(c2.r, c2.g, c2.b, 0)); gr.add_point(.45, (d.c as Color).lerp(c2, .4)); var gt := GradientTexture1D.new(); gt.gradient = gr; m.color_ramp = gt
	g.process_material = m; var q := QuadMesh.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/puff_mix.gdshader" if d.mix else "res://shaders/puff.gdshader")
	sm.set_shader_parameter("noise_t", _noise); sm.set_shader_parameter("energy", d.e); sm.set_shader_parameter("erode", d.er); q.material = sm; g.draw_pass_1 = q
	return g

func burst(kind: String, p: Vector3, ratio := 1.0) -> void:
	var a: Array = _pool[kind]; var g: GPUParticles3D
	if a.size() < 14: g = emitter(kind); add_child(g); a.append(g)
	else: g = a[_next[kind] % a.size()]; _next[kind] += 1
	g.position = p; g.amount_ratio = ratio; g.restart(); g.emitting = true

func warm() -> void:
	for k in P: burst(k, Vector3(0, -30, 0))

func flash(p: Vector2, c: Color, e := 7.0) -> void:
	var l := _lights[_li % 4]; _li += 1; l.l.position = Vector3(p.x, 2, p.y); l.l.light_color = c; l.e = e; l.l.visible = true

func stain(p: Vector2, s := 1.0) -> void:
	var m := _stains[_si % 48]; m.position = Vector3(p.x, .015 + .0004 * (_si % 48), p.y); m.rotation.y = randf() * TAU; m.scale = Vector3(s, 1, s) * randf_range(.7, 1.1); m.visible = true; _si += 1

func shape(mode: int, p: Vector2, r: float, c: Color, dur: float, a := 0.0, y := .06) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = _arc if mode in [0, 5] else _quad; m.material_override = flat(mode); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(p.x, y, p.y); m.rotation.y = a; m.scale = Vector3(r, 1, r); m.set_instance_shader_parameter("col", c); m.set_instance_shader_parameter("p", 0.0); add_child(m); _live.append({m = m, t = 0.0, d = dur}); return m
func slash(p: Vector2, a: float, r: float, c: Color, flip := false, tilt := 0.0) -> void:
	var m := shape(0, p, r, c, .26, a, 1.15); m.rotation.z = tilt
	if flip: m.scale.x *= -1
func ring(p: Vector2, r: float, c: Color, d := .5) -> void: shape(1, p, r, c, d, 0, .12)
func scorch(p: Vector2, r: float, c := FIRE, d := 1.6) -> void: shape(2, p, r, c, d, 0, .07)
func boom(p: Vector2, r: float, ice := false) -> void:
	var c := ICE if ice else FIRE; ring(p, r * 1.25, c); scorch(p, r * .95, c); var v := Vector3(p.x, .5, p.y)
	burst("chunk", v); burst("ice" if ice else "fire", v); burst("shard" if ice else "ember", v); burst("smoke", v); flash(p, c, 9); shake = maxf(shake, .4)

func meteor(to: Vector2, dur: float) -> void:
	var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = .55; s.height = 1.1; s.radial_segments = 9; s.rings = 5; m.mesh = s; var k := StandardMaterial3D.new(); k.albedo_color = Color(.08, .03, .02); k.emission_enabled = true; k.emission = Color(1, .35, .06); k.emission_energy_multiplier = 5; m.material_override = k
	var g := emitter("flame"); g.scale = Vector3.ONE * 2.2; g.local_coords = false; m.add_child(g); add_child(m); _live.append({m = m, t = 0.0, d = dur, to = to})

## 頓幀只凍住角色：光效用真實時間 raw；預警圈與隕石要對準傷害時機，仍用遊戲時間 dt
func tick(dt: float, raw: float) -> void:
	shake = maxf(0, shake - raw * 1.6)
	for i in range(_live.size() - 1, -1, -1):
		var f := _live[i]; f.t += dt if f.has("to") or f.m.material_override == _flat.get(3) else raw
		if f.t >= f.d: f.m.queue_free(); _live.remove_at(i); continue
		if f.has("to"): var q: float = 1.0 - f.t / f.d; f.m.position = Vector3(f.to.x - q * 5, .3 + q * 15, f.to.y - q * 5)
		else: f.m.set_instance_shader_parameter("p", f.t / f.d)
	for l in _lights:
		if l.e > .02: l.e *= exp(-raw * 7); l.l.light_energy = l.e
		else: l.l.visible = false

func clear() -> void:
	for f in _live: f.m.queue_free()
	_live.clear()
	for s in _stains: s.visible = false
