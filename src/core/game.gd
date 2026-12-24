extends Node3D
## 主流程：場景、輸入、戰鬥結算、掉寶、存檔。戰鬥邏輯集中在 step(dt)，可在無畫面測試中直接推進。
var SAVE := "user://save.dat"
var S := Data.fresh(); var ST := {}; var D: Dungeon; var level: Level; var P: Player; var fx: Fx; var ui: Ui; var world := Node3D.new()
var foes: Array[Enemy] = []; var drops: Array[Dictionary] = []; var shots: Array[Dictionary] = []; var strikes: Array[Dictionary] = []; var fires: Array[Dictionary] = []; var timers: Array[Dictionary] = []; var nums: Array[Dictionary] = []
var boss: Enemy; var portal := {}; var time := 0.0; var stop := 0.0; var stop_cd := 0.0; var heavy_cd := 0.0; var kick := Vector2.ZERO; var punch := 0.0; var started := false; var paused := false; var live := true; var can_save := true
var aim := Vector2.ZERO; var hold_l := false; var hold_r := false; var stand := false; var hover: Enemy; var hover_loot = null; var bot: Bot = null
var cam := Camera3D.new(); var focus := Vector2.ZERO; var sun := DirectionalLight3D.new(); var lamp := OmniLight3D.new(); var env := Environment.new(); var flow_t := 0.0; var waves := {}; var explored := {}; var rng := RandomNumberGenerator.new(); var kills := 0; var seals := 0; var need := 3; var run_t := 0.0
var _snd := {}; var _voices: Array[AudioStreamPlayer] = []; var _vi := 0; var _last := {}; var amb := AudioStreamPlayer.new()

func _ready() -> void:
	var args := OS.get_cmdline_user_args(); live = DisplayServer.get_name() != "headless"; can_save = live and not args.has("--bot") and not args.has("--fresh")
	if can_save: _load()
	ST = Data.stats(S); add_child(world); fx = Fx.new(); add_child(fx); _setup_view(); _setup_audio(); P = Player.new(self); add_child(P.rig); ui = Ui.new(self); add_child(ui); enter()
	if args.has("--bot"): bot = Bot.new(self, args); start_game()

func _setup_view() -> void:
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(.012, .016, .026); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(.44, .47, .56); env.ambient_light_energy = .42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 1.25; env.tonemap_white = 6.0
	env.glow_enabled = true; env.glow_intensity = .55; env.glow_strength = 1.0; env.glow_bloom = .02; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_enabled = false  # M1 上要 5.5 ms；改用 tools/bake_ao.py 烘焙的頂點 AO
	env.volumetric_fog_enabled = true; env.volumetric_fog_density = .012; env.volumetric_fog_albedo = Color(.62, .7, .86); env.volumetric_fog_emission = Color(.05, .07, .12); env.volumetric_fog_emission_energy = .08; env.volumetric_fog_length = 48; env.volumetric_fog_ambient_inject = .1; env.volumetric_fog_anisotropy = .3
	env.adjustment_enabled = true; env.adjustment_contrast = 1.08; env.adjustment_saturation = 1.06
	var w := WorldEnvironment.new(); w.environment = env; add_child(w)
	sun.light_color = Color(.72, .8, 1); sun.light_energy = 1.25; sun.shadow_enabled = true; sun.rotation_degrees = Vector3(-52, 155, 0); sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 42; sun.shadow_blur = 1.4; sun.light_volumetric_fog_energy = .45; sun.shadow_opacity = .92; add_child(sun)
	lamp.light_color = Color(1, .74, .5); lamp.omni_range = 9.5; lamp.light_energy = 3.2; lamp.omni_attenuation = 1.1; lamp.light_volumetric_fog_energy = .2; lamp.light_specular = .4; add_child(lamp)
	cam.fov = 36; cam.near = 1; cam.far = 70; add_child(cam); cam.make_current(); apply_settings()

func apply_settings() -> void:
	var v := get_viewport(); v.mesh_lod_threshold = 2.5; v.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL if S.scale < 1 and live else Viewport.SCALING_3D_MODE_BILINEAR; v.scaling_3d_scale = S.scale
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(S.vol, .0001)))

func _setup_audio() -> void:
	for f in ["swing0", "swing1", "swing2", "flesh0", "flesh1", "flesh2", "bone0", "bone1", "bone2", "heavy", "kill", "boom", "fire", "ice", "hurt", "die", "loot", "legend", "level", "potion", "roar", "step", "click"]: _snd[f] = load("res://assets/audio/%s.wav" % f)
	if AudioServer.get_bus_effect_count(0) == 0: AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())  # 多層打擊聲疊加時防爆音
	for i in 20: var a := AudioStreamPlayer.new(); add_child(a); _voices.append(a)
	amb.stream = load("res://assets/audio/ambient.wav"); amb.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD; amb.stream.loop_end = 32000 * 24; amb.volume_db = -9; add_child(amb)
	if live: amb.play()

func sfx(n: String, db := 0.0) -> void:
	if not live: return
	var now := Time.get_ticks_msec()
	if now - _last.get(n, -999) < 45: return
	_last[n] = now; var a := _voices[_vi % 20]; _vi += 1; a.stream = _snd[n]; a.volume_db = db - 4; a.pitch_scale = randf_range(.93, 1.07); a.play()

func say(a: String, b := "") -> void: ui.say(a, b)
func later(d: float, f: Callable) -> void: timers.append({t = d, f = f})

# ---------- 地城 ----------
func enter() -> void:
	for c in world.get_children(): c.queue_free()
	foes.clear(); drops.clear(); shots.clear(); strikes.clear(); fires.clear(); timers.clear(); nums.clear(); portal = {}; waves = {}; explored = {}; kills = 0; seals = 0; need = 0; run_t = 0; fx.clear()
	rng.seed = hash(S.seed * 7 + S.tier); D = Dungeon.new(S.seed + S.tier * 101); level = Level.new(D); world.add_child(level); level.build(fx); var b: int = (S.tier - 1) * 6 + 1
	var alt := 0
	for i in D.rooms.size():
		var R := D.rooms[i]; var lv: int = b + int(R.dist * .7)
		if R.theme in ["start", "boss", "ritual"]: continue
		var kinds: Array = ["skel", "ghoul"] if R.dist < 2 else ["skel", "ghoul", "ghoul", "cult"] if R.dist < 3 else ["skel", "skel", "cult", "ghoul", "brute"]
		for pk in 2:
			var c := D.free_spot(R.rect, .8, 3.0)
			for n in 4 + mini(3, R.dist) + mini(2, S.tier - 1): spawn(kinds[rng.randi() % kinds.size()], _around(c, 3.2), lv)
		alt += 1
		if alt % 2 == 1: need += 1; spawn(["skel", "ghoul", "brute"][rng.randi() % (3 if R.dist > 2 else 2)], _around(R.c, 3), lv + 1, ["swift", "flame", "vamp"][rng.randi() % 3])
	need = mini(3, need); boss = spawn("boss", D.rooms[D.boss_room].c - Vector2(0, 2), b + 6); boss.a = 0
	P.spawn(D.start + Vector2(0, -2)); focus = P.p; D.update_flow(P.p)
	var tint: Color = [Color(.72, .76, .84), Color(.86, .6, .56), Color(.58, .8, .66), Color(.74, .62, .88)][(S.tier - 1) % 4]; env.volumetric_fog_albedo = tint
func _around(c: Vector2, rad: float) -> Vector2:
	for i in 14:
		var p := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * rad
		if not D.blocked(floori(p.x), floori(p.y)) and D.resolve(p, .8).distance_to(p) < .05: return p
	return Vector2(D.nearest_open(c)) + Vector2(.5, .5)
func spawn(k: String, p: Vector2, lv: int, el := "") -> Enemy: var e := Enemy.new(self, k, p, lv, el); foes.append(e); return e
func raise(p: Vector2, lv: int) -> void:
	var e := spawn(["skel", "ghoul", "skel", "cult"][rng.randi() % 4], D.resolve(p, .5), maxi(1, lv)); e.st = "chase"; e.cd = 1; fx.ring(p, 1.6, Fx.FIRE, .8); fx.burst("ember", Vector3(p.x, .2, p.y))

# ---------- 戰鬥 ----------
func near(p: Vector2, r: float) -> Array: return foes.filter(func(e): return not e.dead and e.p.distance_to(p) < r + e.r)
func num(p: Vector3, s: String, c: Color, z := 24) -> void: nums.append({p = p + Vector3(randf_range(-.3, .3), 0, randf_range(-.3, .3)), t = 0.0, s = s, c = c, z = z}); if nums.size() > 60: nums.pop_front()

func hit(e: Enemy, mult: float, o := {}) -> void:
	if e.dead: return
	if e == boss and seals < need:
		num(Vector3(e.p.x, 4, e.p.y), "封印", Color("b9a2ff"), 24); return
	var crit: bool = randf() * 100 < ST.crit; var d: float = maxf(1, roundf(ST.atk * mult * randf_range(.9, 1.1) * (1.0 + ST.cdmg / 100.0 if crit else 1.0) * (1.2 if e.frz > 0 else 1.0)))
	e.hp -= d; e.flash = 1; e.seen = 4; e.wake(); var h := Vector3(e.p.x, 1.1 * e.rig.size, e.p.y); num(h + Vector3(0, .9 * e.rig.size, 0), str(int(d)), Color("ffd34a") if crit else Color("f2ece0"), 36 if crit else 24)
	var s: float = {boss = .05, brute = .4}.get(e.kind, 1.0); var q := e.p - P.p; e.push += q.normalized() * o.get("kb", 2.5) * s
	# w 為打擊重量：0 持續傷害、.5 旋風斬、1 一般、2 重擊
	var w: float = o.get("w", 1.0); var heavy := w >= 2 or (crit and w >= 1); var dir2 := q.normalized()
	if w > 0:
		e.jolt = 1.4 if heavy else .8; impact(.1 if heavy else .05 if w >= 1 else .022, dir2 * (.42 if heavy else .16 * w), .9 if heavy else 0.0)
		if e.kind in ["skel", "ghoul", "cult"] and w >= 1: e.stun = maxf(e.stun, .3 if heavy else .14)
		fx.shape(1, e.p, 1.5 if heavy else .8, Color(1, .85, .6), .2 if heavy else .13, 0, h.y); fx.burst("spark", h - Vector3(dir2.x, 0, dir2.y) * .3)
		if heavy: fx.ring(e.p, 1.9, Color(1, .7, .35), .28); fx.burst("chunk", h, .8); fx.flash(e.p, Color(1, .75, .45), 5); sfx("heavy", -1)
	if o.has("stun") and e.kind != "boss": e.stun = maxf(e.stun, o.stun)
	fx.burst("bone" if e.kind in ["skel", "boss"] else "blood", h, 1.0 if heavy else .6)
	if ST.leech: P.hp = minf(ST.life, P.hp + ST.leech * .5)
	if w > 0: sfx(("bone%d" if e.kind in ["skel", "boss"] else "flesh%d") % (randi() % 3), -1.0 if w >= 1 else -5.0)
	if e.hp <= 0: e.push += dir2 * (9.0 if heavy else 3.5) * s; kill(e)

## 頓幀＋鏡頭衝擊。輕擊有冷卻，避免群戰時連續頓住變成慢動作；重擊冷卻獨立且較長
func impact(sec: float, dir: Vector2, zoom: float) -> void:
	if sec >= .09:
		if heavy_cd <= 0: stop = maxf(stop, sec); heavy_cd = sec + .9; stop_cd = sec + .4
	elif stop_cd <= 0: stop = maxf(stop, sec); stop_cd = sec + .4
	kick += dir; kick = kick.limit_length(.6); punch = maxf(punch, zoom)

func kill(e: Enemy) -> void:
	e.dead = true; e.t = 0; e.rig.mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; e.rig.mi.lod_bias = .4; kills += 1; sfx("kill", -2); sfx("die", -9); impact(.07, Vector2.ZERO, .3); var v := Vector3(e.p.x, 1, e.p.y); fx.burst("bone" if e.kind == "skel" else "blood", v); if e.kind != "skel": fx.stain(e.p, 1.1 * e.rig.size)
	gain_xp(e.K.xp * (1.0 + .22 * (e.lv - 1)) * (3.0 if e.elite else 1.0)); S.ash += e.K.ash + (2 if e.elite else 0)
	if e.frz > 0 and ST.pw.has("amu"): e.frz = 0; fx.boom(e.p, 3, true); sfx("ice"); for q in near(e.p, 3): hit(q, 1.2)
	if ST.pw.has("ring"): P.hp = minf(ST.life, P.hp + ST.life * .03)
	if e.elite: seals += 1; if seals <= need: say("聖印 %d / %d" % [seals, need], "封印已解，前往祭壇終結莫瓦倫" if seals == need else "擊敗其他菁英，解開祭壇的封印")
	if e.elite == "flame": var c := e.p; strike(c, 3, 1.1, e.dmg * 1.3, func(): fx.boom(c, 3); sfx("boom"), null)
	var isb := e == boss; var n := 6 if isb else 3 if e.elite else 1 if rng.randf() < .17 else 0
	for i in n: drop(Data.make_item(rng, e.lv, 3 if isb and i == 0 else Data.roll_rarity(rng, 3.0 if isb else 2.0 if e.elite else 1.0)), e.p)
	if rng.randf() < .11 or e.elite: drop({pot = true}, e.p)
	if isb:
		for q in foes: if not q.dead and q.room == e.room or q.st == "chase" and not q.dead: kill(q)
		say("莫瓦倫已被擊敗", "踏入血門，前往更深的世界層級"); stop = .15; fx.shake = 1; fx.boom(e.p, 7); sfx("roar"); _portal(); save()

func gain_xp(v: float) -> void:
	S.xp += roundi(v)
	while S.xp >= Data.need_xp(S.lvl):
		S.xp -= Data.need_xp(S.lvl); S.lvl += 1; S.pts += 1; ST = Data.stats(S); P.hp = ST.life; P.fury = 100; sfx("level"); say("等級 %d" % S.lvl, "獲得 1 點技能點，按 K 分配"); fx.ring(P.p, 6, Color(1, .75, .35), 1); fx.burst("holy", Vector3(P.p.x, .3, P.p.y)); fx.flash(P.p, Color(1, .75, .35), 9); save()

func hurt(d: float, src) -> void:
	if P.inv > 0 or P.dead or P.act == "leap": return
	d = maxf(1, roundf(d * (1.0 - ST.dr))); P.hp -= d; num(Vector3(P.p.x, 2.2, P.p.y), "-%d" % d, Color("ff5a48"), 26); ui.pain(d / ST.life); fx.shake = maxf(fx.shake, .22); impact(.06, (P.p - src.p).normalized() * .3 if src else Vector2.ZERO, 0.0); sfx("hurt"); fx.burst("blood", Vector3(P.p.x, 1.2, P.p.y), .5)
	if src and src.elite == "vamp": src.hp = minf(src.hpm, src.hp + src.hpm * .08)
	if P.hp <= 0:
		if ST.pw.has("chest") and P.guard <= 0: P.guard = 60; P.hp = ST.life * .5; P.inv = 1.5; fx.ring(P.p, 5, Color(1, .8, .5), .8); say("不屈", "傳奇胸甲抵擋了致命一擊"); return
		P.hp = 0; P.dead = true; P.act = ""; P.dt_dead = 0; P.y = 0; P.rig.position.y = 0; hold_l = false; hold_r = false; save(); later(1.3, ui.show_dead)

func revive() -> void:
	P.spawn(D.start + Vector2(0, -2)); focus = P.p; strikes.clear(); shots.map(func(s): s.m.queue_free()); shots.clear()
	for e in foes: if not e.dead: e.st = "idle"; e.stun = 0; e.frz = 0
	if not boss.dead: boss.hp = boss.hpm; boss.phase = 0; boss.intro = false; boss.p = boss.home; boss.rig.par("tint", Color(0, 0, 0, 0))

func strike(c: Vector2, r: float, d: float, dmg: float, f: Callable, src) -> void: fx.shape(3, c, r, Color(1, .16, .05), d, 0, .09); strikes.append({c = c, r = r, t = d, dmg = dmg, f = f, src = src})
func burn(p: Vector2) -> void: fires.append({p = p, t = 2.5, n = 0.0}); fx.scorch(p, 1.1, Fx.FIRE, 2.5)
func shoot(p: Vector2, a: float, sp: float, dmg: float, own: bool, src) -> void:
	var n := Node3D.new(); n.position = Vector3(p.x, 1.1, p.y); n.rotation.y = a; world.add_child(n)
	if own:
		var m := MeshInstance3D.new(); m.mesh = fx._arc; m.material_override = fx.flat(5); m.scale = Vector3(1.8, 1, 1.8); m.position.z = -1.1; m.set_instance_shader_parameter("col", Color(1, .38, .1)); n.add_child(m)
	else:
		var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = .17; s.height = .34; s.radial_segments = 10; s.rings = 6; m.mesh = s; m.material_override = _orb(); n.add_child(m)
	if live: var g := fx.emitter("flame"); g.amount = 34 if own else 12; g.local_coords = false; if own: g.process_material.emission_sphere_radius = 1.0; g.process_material.gravity = Vector3(0, 1, 0); n.add_child(g)
	shots.append({p = p, a = a, sp = sp, dmg = dmg, own = own, src = src, m = n, life = .75 if own else 2.6, r = 1.5 if own else .35, seen = {}})
var _om: StandardMaterial3D
func _orb() -> StandardMaterial3D:
	if not _om: _om = StandardMaterial3D.new(); _om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _om.albedo_color = Color(6, 2, .5)
	return _om

# ---------- 掉落 ----------
func drop(it: Dictionary, p: Vector2) -> void:
	var pot := it.has("pot"); var c: Color = Color(1, .12, .08) if pot else Data.RCOL[it.r]; var n := Node3D.new(); var m := MeshInstance3D.new(); var k := StandardMaterial3D.new(); k.albedo_color = c; k.emission_enabled = true; k.emission = c; k.emission_energy_multiplier = .5; k.metallic = .6; k.roughness = .3
	if pot: var s := SphereMesh.new(); s.radius = .16; s.height = .32; m.mesh = s
	else: var b := PrismMesh.new(); b.size = Vector3(.3, .42, .3); m.mesh = b
	m.material_override = k; n.add_child(m)
	if not pot and it.r >= 1:
		var b := MeshInstance3D.new(); var q := QuadMesh.new(); var h: float = [0, 2, 4.5, 11][it.r]; q.size = Vector2(.16 if it.r < 3 else .42, h); q.center_offset = Vector3(0, h / 2, 0); b.mesh = q; b.material_override = fx.flat(4); b.set_instance_shader_parameter("col", c); b.rotation.y = PI / 4; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(b)
	world.add_child(n); var e := D.resolve(p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(.6, 1.8), .4)
	if not D.los(p, e): e = p  # 隔著牆或箱子就留在原地，確保撿得到
	var oc := D.nearest_open(e)
	if oc.x >= 0: var ov := Vector2(oc) + Vector2(.5, .5); e = ov + (e - ov).limit_length(.7)  # 不可掉進主角擠不進的窄縫
	n.position = Vector3(p.x, .5, p.y); drops.append({it = it, n = n, g = m, a = p, p = e, t = 0.0, box = Rect2()})
	if not pot and it.r == 3: later(.35, sfx.bind("legend")); fx.flash(p, c, 8)
func take(d: Dictionary) -> void:
	if d.it.has("pot"):
		if P.pots >= 6: return
		P.pots += 1; sfx("potion")
	else:
		if S.bag.size() >= Data.BAG: say("背包已滿", "按 I 開啟行囊，分解不需要的裝備"); return
		if not S.eq.has(d.it.slot): S.eq[d.it.slot] = d.it; ST = Data.stats(S); num(Vector3(P.p.x, 2.4, P.p.y), "已裝備 " + d.it.name, Data.RCOL[d.it.r], 20)
		else: S.bag.append(d.it)
		sfx("loot"); save()
	d.n.queue_free(); drops.erase(d)
func _open(c: Dictionary) -> void:
	c.open = true; sfx("loot"); fx.burst("holy", Vector3(c.p.x, .8, c.p.y)); fx.flash(c.p, Color(1, .75, .35), 6); var f := Vector2(sin(c.node.rotation.y), cos(c.node.rotation.y)) * 1.3; var lv: int = (S.tier - 1) * 6 + 3
	for i in 3 + c.bonus: drop(Data.make_item(rng, lv, 3 if c.bonus and i == 0 else maxi(1, Data.roll_rarity(rng, 2))), c.p + f)
	drop({pot = true}, c.p + f)
func _portal() -> void:
	var c := Vector2(D.nearest_open(D.rooms[D.boss_room].c + Vector2(0, 6))) + Vector2(.5, .5); var n := Node3D.new(); n.position = Vector3(c.x, 0, c.y); n.rotation.y = PI / 4; world.add_child(n); var m := MeshInstance3D.new(); m.mesh = MeshLib.get_mesh("portal"); n.add_child(m)
	var q := MeshInstance3D.new(); var k := QuadMesh.new(); k.size = Vector2(2.9, 4.3); q.mesh = k; q.position.y = 2.1; q.material_override = fx.flat(6); q.set_instance_shader_parameter("col", Color(1, .1, .05)); n.add_child(q); var l := OmniLight3D.new(); l.light_color = Color(1, .15, .08); l.light_energy = 5; l.omni_range = 9; l.position = Vector3(0, 2, 1); n.add_child(l); portal = {p = c}

# ---------- 迴圈 ----------
func wish() -> Vector2:
	if bot: return Vector2.ZERO
	var x := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)); var y := float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	return (Vector2(1, -1) * x + Vector2(1, 1) * y).normalized()

func step(dt: float) -> void:
	time += dt; run_t += dt
	for i in range(timers.size() - 1, -1, -1):
		timers[i].t -= dt
		if timers[i].t <= 0: var f: Callable = timers[i].f; timers.remove_at(i); f.call()
	P.step(dt); flow_t -= dt
	if flow_t <= 0: flow_t = .3; D.update_flow(P.p); explored[D.room_at(P.p)] = true
	for e in foes.duplicate(): e.step(dt)
	foes = foes.filter(func(e): return not e.gone)
	_shots(dt)
	for i in range(strikes.size() - 1, -1, -1):
		var s := strikes[i]; s.t -= dt
		if s.t <= 0: strikes.remove_at(i); s.f.call(); if s.c.distance_to(P.p) < s.r + P.r * .4: hurt(s.dmg, s.src)
	for f in fires: f.t -= dt; f.n -= dt; if f.n <= 0: f.n = .5; fx.burst("fire", Vector3(f.p.x, .2, f.p.y), .2); for e in near(f.p, .9): hit(e, .3, {kb = 0.0, w = 0.0})
	fires = fires.filter(func(f): return f.t > 0)
	for d in drops.duplicate():
		d.t += dt; var k := clampf(d.t / .5, 0, 1); var q: Vector2 = d.a.lerp(d.p, k); d.n.position = Vector3(q.x, .38 + sin(k * PI) * 1.6 + (sin(time * 3) * .06 if k == 1 else 0.0), q.y); d.g.rotation.y = time * 1.5
		if d.it.has("pot") and k == 1 and d.p.distance_to(P.p) < 1.5: take(d)
	for c in level.chests: if not c.open and not c.locked and c.p.distance_to(P.p) < 1.8: _open(c)
	_ritual(dt)
	if portal and portal.p.distance_to(P.p) < 1.3 and not P.dead: S.tier += 1; save(); enter(); say("世界層級 %d" % S.tier, "亡者更強，戰利品也更豐厚")

func _shots(dt: float) -> void:
	for s in shots:
		s.life -= dt; s.p += Vector2(sin(s.a), cos(s.a)) * s.sp * dt; s.m.position = Vector3(s.p.x, 1.1, s.p.y)
		if s.own:
			for e in near(s.p, s.r): if not s.seen.has(e): s.seen[e] = 1; hit(e, s.dmg, {kb = 3.0})
		elif s.p.distance_to(P.p) < s.r + P.r and not P.dead: if P.inv <= 0: s.life = 0; hurt(s.dmg, s.src)
		if not D.open_at(s.p): s.life = 0
		if s.life <= 0: s.m.queue_free(); fx.burst("ember", Vector3(s.p.x, 1.1, s.p.y), .4)
	shots = shots.filter(func(s): return s.life > 0)

## 詛咒聖壇事件：三波共 30 名敵人，清空後解鎖寶箱
func _ritual(dt: float) -> void:
	var s := level.shrine
	if s.is_empty(): return
	if s.state == 0 and s.p.distance_to(P.p) < 2.6: s.state = 1; waves = {n = 0, t = 0.0}; say("詛咒聖壇", "撐過三波亡者，寶箱便會開啟"); sfx("roar"); fx.shake = .5
	if s.state != 1: return
	waves.t -= dt
	if waves.n < 3 and waves.t <= 0:
		waves.n += 1; waves.t = 9.0; var lv: int = (S.tier - 1) * 6 + 2
		for i in 10: raise(Vector2(D.free_spot(s.room, .5, 1.5)), lv)
	elif waves.n == 3 and not foes.any(func(e): return not e.dead and D.room_at(e.p) == D.room_at(s.p)): s.state = 2; s.chest.locked = false; say("聖壇已淨化", "寶箱已解鎖"); sfx("level")

func start_game() -> void: started = true; ui.start(); say("世界層級 %d" % S.tier if S.tier > 1 else "枯骸墓園", "擊敗三名菁英取得聖印，解開祭壇的封印")
func ground(m: Vector2) -> Vector2: var o := cam.project_ray_origin(m); var d := cam.project_ray_normal(m); var t := -o.y / d.y; return Vector2(o.x + d.x * t, o.z + d.z * t)
func _pick() -> void:
	var m := get_viewport().get_mouse_position(); aim = ground(m); hover = null; var o := cam.project_ray_origin(m); var d := cam.project_ray_normal(m); var b := 1e9
	for e in foes:
		if e.dead or not e.vis: continue
		var s := e.rig.size; var q := (Vector3(e.p.x, s, e.p.y) - o).cross(d).length() / s
		if q < .8 and q < b: b = q; hover = e
	hover_loot = null
	for x in drops: if x.box.has_point(m): hover_loot = x; hover = null

func _process(raw: float) -> void:
	var dt := minf(raw, .05)
	stop_cd -= dt; heavy_cd -= dt
	if stop > 0: stop -= dt; dt *= .03
	if started and not paused:
		if bot: bot.think(dt)
		elif not P.dead: _pick()
		step(dt)
	elif not started: time += dt; P.rig.position = Vector3(P.p.x, 0, P.p.y); P.rig.rotation.y = .5; P.rig.pose(dt, 0, "", 0, time)
	if not paused: fx.tick(dt, raw)
	level.tick(dt, time, focus); _view(raw); ui.tick(raw)
	if bot: bot.after(raw)

func _view(dt: float) -> void:
	focus = focus.lerp(P.p, 1.0 - exp(-dt * 7)); RenderingServer.global_shader_parameter_set("hero_pos", Vector3(P.p.x, 0, P.p.y)); lamp.position = Vector3(P.p.x + .8, 3.0, P.p.y + .8)
	if not started: var h := Vector3(P.p.x, 0, P.p.y); cam.position = h + Vector3(3.1 + sin(time * .15) * .3, 1.7, 5.2); cam.look_at(h + Vector3(-1.35, 1.75, 0)); return
	kick *= exp(-dt * 11); punch *= exp(-dt * 9); cam.fov = 36.0 - punch * 1.6
	var j := Vector3(kick.x, 0, kick.y) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * fx.shake * .45; var f := Vector3(focus.x, 0, focus.y); cam.position = f + Vector3(8.7, 14.7, 8.7) + j; cam.look_at(f + Vector3(-.4, .4, -.4) + j)

func _unhandled_input(e: InputEvent) -> void:
	if not started or bot: return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			hold_l = e.pressed and not paused and not P.dead
			if hold_l:
				_pick(); P.goal = null; P.path.clear(); P.loot = hover_loot; P.tgt = hover
		elif e.button_index == MOUSE_BUTTON_RIGHT: hold_r = e.pressed and not paused and not P.dead
	elif e is InputEventKey and not e.echo:
		var k: int = e.physical_keycode
		if k == KEY_SHIFT: stand = e.pressed
		if not e.pressed: return
		if ui.key(k) or paused or P.dead: return
		var i: int = {KEY_1: 2, KEY_2: 3, KEY_3: 4, KEY_4: 5, KEY_SPACE: 6, KEY_Q: 7}.get(k, -1)
		if i >= 0: P.cast(i, aim)
		if k == KEY_E:
			var c := drops.filter(func(d): return not d.it.has("pot") and d.p.distance_to(P.p) < 4.5); c.sort_custom(func(a, b): return a.p.distance_to(P.p) < b.p.distance_to(P.p)); if c: P.loot = c[0]
func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT: hold_l = false; hold_r = false; stand = false
	if w == NOTIFICATION_WM_CLOSE_REQUEST: save()

# ---------- 存檔 ----------
func save() -> void:
	if not can_save: return
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null: push_warning("無法寫入存檔：%s" % error_string(FileAccess.get_open_error())); return
	f.store_var(S); f.close(); DirAccess.rename_absolute(SAVE + ".tmp", SAVE)
func _load() -> void:
	if not FileAccess.file_exists(SAVE): return
	var f := FileAccess.open(SAVE, FileAccess.READ); var d := Data.migrate(f.get_var()) if f else {}
	if d.is_empty(): DirAccess.copy_absolute(SAVE, SAVE + ".bad"); push_warning("存檔無法讀取，已備份為 save.dat.bad")
	else: S = d
