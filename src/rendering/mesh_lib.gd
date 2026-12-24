class_name MeshLib
## 把 sculta 輸出的多部件 GLB 合併成單一表面：頂點色存 sRGB 底色與發光、UV.x 存材質類別×2＋金屬度、UV.y 存粗糙度、CUSTOM0 存靜止姿勢座標與烘焙 AO。
## 材質類別對應 body.gdshader 的 fragment
const BONES := ["hips", "torso", "head", "uarm_l", "farm_l", "uarm_r", "farm_r", "thigh_l", "shin_l", "thigh_r", "shin_r", "weapon", "cape1", "cape2", "cape3"]
const PARENT := [-1, 0, 1, 1, 3, 1, 5, 0, 7, 0, 9, 6, 1, 12, 13]
const JOINT: Array[Vector3] = [Vector3(0, .95, 0), Vector3(0, 1.04, 0), Vector3(0, 1.62, 0), Vector3(.3, 1.5, 0), Vector3(.335, 1.21, 0), Vector3(-.3, 1.5, 0), Vector3(-.335, 1.21, 0),
	Vector3(.12, .93, 0), Vector3(.13, .5, 0), Vector3(-.12, .93, 0), Vector3(-.13, .5, 0), Vector3(-.35, .86, 0), Vector3(0, 1.54, -.15), Vector3(0, 1.12, -.17), Vector3(0, .7, -.2)]
const KIND := {steel = 1, steel2 = 1, gold = 1, iron = 1, rust = 1, trim = 1, blade = 1, glove = 1, mail = 2, cape = 3, robe = 3, rag = 3, sash = 3, mantle = 3, pants = 3, rope = 3, fur = 3, leather = 4, skin = 5, gore = 5, bone = 6, horn = 6, claw = 6, teeth = 6, wood = 6}
static var _cache := {}
## 跨關節連續網格：三根骨頭、兩個關節高度與過渡半寬
const CHAIN := {arm_l = [1, 3, 4, 0, 0, 1.21, .07], arm_r = [1, 5, 6, 0, 0, 1.21, .07], leg_l = [0, 7, 8, .9, .08, .5, .075], leg_r = [0, 9, 10, .9, .08, .5, .075], trunk = [2, 1, 0, 1.61, .05, 1.04, .08]}
static var _mats := {}

static func tex(n: String) -> Texture2D: return load("res://assets/textures/%s.png" % n)
static func material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % kind)
		m.set_shader_parameter("rock_a", tex("rock_a")); m.set_shader_parameter("noise_t", tex("noise"))
		if kind == "ground": for k in ["floor_a", "floor_n", "floor_o", "dirt_a", "dirt_n"]: m.set_shader_parameter(k, tex(k))
		_mats[kind] = m
	return _mats[kind]

## only：只取名稱前綴相符的部件（例如寶箱的 lid）；skip 則排除
static func get_mesh(n: String, skinned := false, only := "", skip := "") -> ArrayMesh:
	var key := "%s|%s|%s|%s" % [n, skinned, only, skip]
	if _cache.has(key): return _cache[key]
	var root: Node3D = load("res://assets/models/%s.glb" % n).instantiate()
	var V := PackedVector3Array(); var NN := PackedVector3Array(); var CO := PackedColorArray(); var UV := PackedVector2Array(); var C0 := PackedFloat32Array(); var IX := PackedInt32Array(); var BO := PackedInt32Array(); var WE := PackedFloat32Array()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var part := String(mi.name).get_slice("__", 0)
		if (only != "" and part != only) or (skip != "" and part == skip): continue
		var xf := mi.transform; var p := mi.get_parent()
		while p is Node3D: xf = p.transform * xf; p = p.get_parent()
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s); var v: PackedVector3Array = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array); var base := V.size()
			var nn: PackedVector3Array = Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			for i in nn.size(): nn[i] = nn[i].normalized()
			V.append_array(v); NN.append_array(nn)
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
			var flip := xf.basis.determinant() < 0
			for i in range(0, ix.size(), 3): IX.append(ix[i] + base); IX.append(ix[i + (2 if flip else 1)] + base); IX.append(ix[i + (1 if flip else 2)] + base)
			var m := mi.mesh.surface_get_material(s) as BaseMaterial3D; var col := m.albedo_color; var e := 0.0
			if m.emission_enabled:
				var ec := m.emission; var mx := maxf(ec.r, maxf(ec.g, ec.b)); e = clampf(mx * m.emission_energy_multiplier / 8.0, .02, 1.0); col = Color(ec.r / mx, ec.g / mx, ec.b / mx)
			var co := PackedColorArray(); co.resize(v.size()); co.fill(Color(col.r, col.g, col.b, e))
			if not skinned and e == 0.0 and a[Mesh.ARRAY_COLOR]:  # 場景物直接把烘焙 AO 乘進頂點色
				for i in v.size(): var q: float = lerpf(.4, 1.08, smoothstep(.1, .85, a[Mesh.ARRAY_COLOR][i].r)); co[i] = Color(minf(1, col.r * q), minf(1, col.g * q), minf(1, col.b * q), 0)
			CO.append_array(co)
			var uv := PackedVector2Array(); uv.resize(v.size()); uv.fill(Vector2((KIND.get(m.resource_name, 0) * 2 if skinned else 0) + m.metallic, m.roughness)); UV.append_array(uv)
			if skinned:
				_weights(part, v, BO, WE); var ao = a[Mesh.ARRAY_COLOR]; var o := C0.size(); C0.resize(o + v.size() * 4)
				for i in v.size(): C0[o + i * 4] = v[i].x; C0[o + i * 4 + 1] = v[i].y; C0[o + i * 4 + 2] = v[i].z; C0[o + i * 4 + 3] = ao[i].r if ao else 1.0
	root.free()
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_NORMAL] = NN; A[Mesh.ARRAY_COLOR] = CO; A[Mesh.ARRAY_TEX_UV] = UV; A[Mesh.ARRAY_INDEX] = IX
	var flags := 0
	if skinned: A[Mesh.ARRAY_BONES] = BO; A[Mesh.ARRAY_WEIGHTS] = WE; A[Mesh.ARRAY_CUSTOM0] = C0; flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, A, [], {}, material("body" if skinned else "prop"), n, flags); im.generate_lods(60, 25, [])
	var out := im.get_mesh(); _cache[key] = out; return out

static func _weights(part: String, v: PackedVector3Array, BO: PackedInt32Array, WE: PackedFloat32Array) -> void:
	if part == "cape" or part == "skirt":
		for p in v:
			if part == "cape":
				var t := clampf((1.54 - p.y) / .42, 0, 2.0); var i := mini(int(t), 1); var f := t - i
				BO.append_array([12 + i, 13 + i, 0, 0]); WE.append_array([1 - f, f, 0, 0])
			else:
				var t := clampf((.98 - p.y) / .75, 0, 1) * .85; var s := smoothstep(-.12, .12, p.x)
				BO.append_array([0, 7, 9, 0]); WE.append_array([1 - t, t * s, t * (1 - s), 0])
		return
	if CHAIN.has(part):
		var c: Array = CHAIN[part]
		for p in v:
			# a：近端→中段，b：中段→遠端；肩部另依離身體中線的距離過渡，避免腋下被手臂扯開
			var a := smoothstep(c[3] + c[4], c[3] - c[4], p.y); var e := smoothstep(c[5] + c[6], c[5] - c[6], p.y)
			if part.begins_with("arm"): a = smoothstep(.13, .27, absf(p.x))
			BO.append_array([c[0], c[1], c[2], 0]); WE.append_array([1 - a, a * (1 - e), a * e, 0])
		return
	var b := BONES.find(part); assert(b >= 0, "未知的骨骼部件：" + part)
	var bo := PackedInt32Array(); bo.resize(v.size() * 4); bo.fill(b); BO.append_array(bo)
	var we := PackedFloat32Array(); we.resize(v.size() * 4); we.fill(.25); WE.append_array(we)
