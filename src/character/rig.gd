class_name Rig extends Node3D
## 共用骨架與程序化動畫。模型面向 +Z。
var skel := Skeleton3D.new()
var mi := MeshInstance3D.new()
var ph := randf() * 9.0
var hunch := 0.0
var robe := false
var size := 1.0
var jolt := 0.0  # 受擊後仰與擠壓，1 為一般受擊
var _e: Array[Vector3] = []
var _hip := .95

func _init(model: String, sc := 1.0) -> void:
	hunch = {ghoul = .7, brute = .22}.get(model, 0.0); robe = model in ["cult", "boss"]; size = sc
	add_child(skel); skel.scale = Vector3.ONE * sc
	for i in MeshLib.BONES.size():
		skel.add_bone(MeshLib.BONES[i]); var p: int = MeshLib.PARENT[i]
		if p >= 0: skel.set_bone_parent(i, p)
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, MeshLib.JOINT[i] - (MeshLib.JOINT[p] if p >= 0 else Vector3.ZERO))); _e.append(Vector3.ZERO)
	skel.reset_bone_poses(); mi.mesh = MeshLib.get_mesh(model, true); skel.add_child(mi); mi.skin = skel.create_skin_from_rest_transforms(); mi.skeleton = NodePath("..")
	mi.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))

func par(k: StringName, v) -> void: mi.set_instance_shader_parameter(k, v)
func _s(i: int, x: float, y: float, z: float, f: float) -> void:
	_e[i] = _e[i].lerp(Vector3(x, y, z), f); skel.set_bone_pose_rotation(i, Quaternion.from_euler(_e[i]))

func pose(dt: float, run: float, act: String, k: float, t: float) -> void:
	var f := 1.0 - exp(-dt * (30.0 if act != "" else 45.0 if jolt > .3 else 14.0)); var s := sin(ph); var c := cos(ph); var idle := 1.0 - run
	var tx := hunch + .17 * run + sin(t * 1.8 + size) * .03 * idle; var ty := -s * .2 * run; var hy := s * .1 * run; var hip := .95 + absf(c) * .07 * run - .02
	var aR := Vector3(.75 * s * run + .08, 0, -.12); var aL := Vector3(-.75 * s * run + .08, 0, .12); var fR := -.45 - .55 * run; var fL := -.4 - .75 * run
	var lR := -.85 * s * run; var lL := .85 * s * run; var kR := .12 + maxf(0, c) * 1.15 * run; var kL := .12 + maxf(0, -c) * 1.15 * run; var wx := .35; var hx := -hunch * .8
	if hunch > .5: aR.x -= .95; aL.x -= .95
	if robe: aR = Vector3(-.55, 0, -.15); fR = -.75; wx = 1.25; hy = 0
	if robe: lR *= .3; lL *= .3; kR *= .3; kL *= .3
	match act:
		"swing_r", "swing_l":
			var d := -1.0 if act == "swing_r" else 1.0; var q := -k / .35 if k < .35 else lerpf(-1, 1.15, smoothstep(.35, .62, k))
			ty = d * q * -1.1; hy = ty * .3; aR = Vector3(-1.4, d * q * -.5, -.1); aL = Vector3(-1.0, 0, .35); fR = -.12; fL = -.9; tx += .2; lR = .5; lL = -.5; kR = .5; kL = .35; hip -= .07; wx = .1
		"claw":
			var q := smoothstep(.2, .5, k) - smoothstep(.6, 1.0, k); aL = Vector3(lerpf(-2.2, -.7, q), 0, -.35); aR = Vector3(lerpf(-2.3, -.6, q), 0, .35); fL = -.3; fR = -.3; tx += .35 * q; hx = -.9
		"over":
			var q := smoothstep(0, .45, k) if k < .45 else 1.0 - smoothstep(.45, .6, k)
			aR = Vector3(lerpf(-.7, -2.9, q), 0, .15); aL = Vector3(lerpf(-.8, -2.7, q), 0, -.25); fR = -.3; fL = -.5; tx += lerpf(.6, -.25, q); lR = .45; lL = -.55; kR = .6; kL = .3; hip -= .08; wx = .1
		"spin": aR = Vector3(-1.45, 0, -.55); aL = Vector3(-1.2, 0, .7); fR = 0; fL = 0; tx += .22; lR = .4; lL = -.4; kR = .5; kL = .3; hip -= .08; wx = 0
		"cast": aR = Vector3(-2.3, 0, -.25); aL = Vector3(-2.1, 0, .45); fR = -.35; fL = -.3; tx -= .15; wx = 1.6; hx -= .15
		"roll": tx = 1.3; aR = Vector3(-1.6, 0, 0); aL = aR; lR = -1.8; lL = -1.9; kR = 2.1; kL = 2.1; hip = .5
		"dead": tx += .1; aR = Vector3(-.4, 0, -.9); aL = Vector3(-.2, 0, .8); lR = .15; lL = -.25; kR = .3; kL = .5; hx = .3
	if robe:
		# 法杖保持直立，只在重擊時前傾；長袍的腿部動作縮小以免布料打結
		wx = -(aR.x + fR + tx) + (lerpf(1.1, -.35, smoothstep(0, .45, k)) if act == "over" and k < .5 else 1.1 if act == "over" else 0.0)
		lR = clampf(lR, -.25, .25); lL = clampf(lL, -.25, .25); kR = minf(kR, .3); kL = minf(kL, .3)
	if jolt > .01:
		tx -= jolt * .5; hx -= jolt * .45; aL.z += jolt * .4; aR.z -= jolt * .4; kR += jolt * .2; kL += jolt * .2
	skel.scale = Vector3(1 + .1 * jolt, 1 - .13 * jolt, 1 + .1 * jolt) * size
	_hip = lerpf(_hip, hip, f); skel.set_bone_pose_position(0, Vector3(0, _hip, 0))
	_s(0, 0, hy, 0, f); _s(1, tx, ty - hy, 0, f); _s(2, hx - tx * .3, -ty * .6, 0, f); _s(3, aL.x, aL.y, aL.z, f); _s(4, fL, 0, 0, f); _s(5, aR.x, aR.y, aR.z, f); _s(6, fR, 0, 0, f)
	_s(7, lL, 0, .03, f); _s(8, kL, 0, 0, f); _s(9, lR, 0, -.03, f); _s(10, kR, 0, 0, f); _s(11, wx, 0, 0, f)
	# 披風：三節骨頭依速度揚起並帶延遲擺動
	var w := .1 + run * .42; var g := 1.0 - exp(-dt * 7.0)
	_s(12, w * .8 - tx * .8 + sin(t * 2.1) * .03, 0, s * .06 * run, g); _s(13, w * .55 + sin(t * 2.6 - 1.0 + ph * .5) * (.05 + .1 * run), 0, sin(t * 1.7) * .05, g); _s(14, w * .3 + sin(t * 3.1 - 2.0 + ph * .5) * (.08 + .14 * run), 0, sin(t * 2.0 - 1.0) * .06, g)
