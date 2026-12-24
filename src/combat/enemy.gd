class_name Enemy extends RefCounted
## 單一敵人：狀態機（idle → chase → atk）、受擊反應、Boss 招式。
var g; var kind: String; var K: Dictionary; var rig: Rig; var p: Vector2; var a: float; var r: float; var lv: int
var hp: float; var hpm: float; var dmg: float; var sp: float; var elite := ""; var name: String
var st := "idle"; var t := 0.0; var cd := randf(); var wt := 1.0; var act := ""; var done := false
var stun := 0.0; var frz := 0.0; var flash := 0.0; var jolt := 0.0; var push := Vector2.ZERO; var run := 0.0; var seen := 0.0
var dead := false; var gone := false; var phase := 0; var intro := false; var mode := ""; var rain := 0.0; var los_t := 0.0; var sees := false; var clear := false; var home: Vector2; var nr := .5; var room := -1; var vis := true

func _init(game, k: String, pos: Vector2, level: int, el := "") -> void:
	g = game; kind = k; K = Data.FOES[k]; p = pos; home = pos; lv = level; elite = el; a = randf() * TAU
	var m := 1.25 if el else 1.0; var tier: float = 1.0 + .22 * (g.S.tier - 1)
	rig = Rig.new(k, K.scale * m); g.world.add_child(rig); r = K.r * m; hpm = K.hp * (1.0 + .3 * (lv - 1)) * (3.2 if el else 1.0) * tier; hp = hpm; dmg = K.dmg * (1.0 + .15 * (lv - 1)) * (1.25 if el else 1.0) * tier
	sp = K.sp * randf_range(.9, 1.1) * (1.4 if el == "swift" else 1.0); name = (Data.ELITE[el][0] if el else "") + K.n
	if el: var c: Color = Data.ELITE[el][1]; rig.par("tint", Color(c.r, c.g, c.b, .55))
	nr = minf(r, Dungeon.BODY)  # 對牆與場景物的半徑不超過導航留白，大型敵人才不會卡在窄處
	room = g.D.room_at(p); _sync()

func _sync() -> void: rig.position = Vector3(p.x, (.05 + sin(g.time * 2.0 + lv) * .04) if rig.robe else 0.0, p.y); rig.rotation.y = a
func height() -> float: return 1.0 * rig.size

func wake(chain := true) -> void:
	if st != "idle" or dead or (kind == "boss" and g.seals < g.need): return
	st = "chase"; cd = randf_range(.2, .8)
	if chain and kind != "boss": for q in g.foes: if q != self and q.st == "idle" and q.kind != "boss" and q.p.distance_to(p) < 6.5: q.wake(false)
	if kind == "boss" and not intro: intro = true; g.say("燼冠主教 莫瓦倫", "「你的骨，亦將成薪。」"); g.fx.shake = .7; g.sfx("roar")

func step(dt: float) -> void:
	flash = maxf(0, flash - dt * 7); jolt = maxf(0, jolt - dt * 5); rig.jolt = jolt * (.35 if kind == "boss" else .6 if kind == "brute" else 1.0); seen = maxf(0, seen - dt); var d3: Vector2 = g.P.p - p; var d := d3.length()
	if dead:
		t += dt; p = g.D.resolve(p + push * dt * 2.4, nr); push *= exp(-dt * 6); rig.position.x = p.x; rig.position.z = p.y; rig.pose(dt, 0, "dead", 0, g.time); var k := smoothstep(0, .5, t); rig.skel.rotation.x = -k * PI * .5; rig.skel.position.y = k * .16; rig.par("flash", 0.0); rig.par("dissolve", smoothstep(1.4, 3.4, t))
		if t > 3.5: rig.queue_free(); gone = true
		return
	var nv := d < 27.0
	if nv != vis: vis = nv; rig.visible = nv
	if not vis and st == "idle": return
	var pact := ""; var k := 0.0; var go := 0.0; var frozen := frz > 0 or stun > 0
	if frz > 0: frz -= dt
	if stun > 0: stun -= dt
	if push.length_squared() > .01: p = g.D.resolve(p + push * dt * 2.4, nr); push *= exp(-dt * 7)
	if not frozen:
		cd -= dt
		if g.P.dead and st == "chase": st = "idle"
		los_t -= dt
		if los_t <= 0: los_t = .25 + randf() * .1; sees = d < 24 and g.D.los(p, g.P.p, Dungeon.SIGHT); clear = sees and g.D.los(p, g.P.p)
		match st:
			"idle": if not g.P.dead and d < (15.0 if kind == "boss" else 11.5) and sees: wake()
			"chase":
				var dir := d3 / maxf(d, .01) if clear else g.D.flow_dir(p) as Vector2
				if dir == Vector2.ZERO and sees: dir = d3 / maxf(d, .01)
				if dir != Vector2.ZERO: a = lerp_angle(a, atan2(dir.x, dir.y), 1.0 - exp(-dt * 8))
				var reach: float = K.rg + r * .3
				go = 1.0 if d > K.rg * .85 + r * .3 or not sees else 0.0
				if kind == "cult" and d < 4.5 and sees: go = -.7
				if go != 0:
					var sep := Vector2.ZERO
					for q in g.foes:
						if q != self and not q.dead: var v: Vector2 = p - q.p; var m: float = r + q.r + .15; var l := v.length_squared(); if l < m * m and l > .0001: l = sqrt(l); sep += v / l * (m - l) * 3.0
					p = g.D.resolve(p + (dir * go + sep) * sp * dt, nr); run = minf(1, run + dt * 8)
				if sees and d < reach + (9.0 if kind == "boss" else 0.0) and cd <= 0: _begin(d)
			"atk":
				t += dt; k = t / wt; pact = act
				if kind == "boss": _boss(k, dt)
				elif k >= .5 and not done: done = true; _strike(d3, d)
				if k >= 1: st = "chase"; cd = (.35 if hp < hpm * .4 else .8) if kind == "boss" else randf_range(.5, 1.3)
		if go == 0: run = maxf(0, run - dt * 8)
		var m2: float = r + g.P.r * .7
		if d < m2 and d > .01 and g.P.act != "leap": p = g.D.resolve(p - d3 / d * (m2 - d), nr)
		rig.ph += dt * sp * 2.5 * signf(go if go != 0 else run); rig.pose(dt, run, pact, k, g.time)
	elif frz <= 0: rig.pose(dt, 0, "", 0, g.time)  # 硬直時仍要播放受擊姿勢
	_sync(); rig.par("flash", flash); rig.par("frost", clampf(frz * 3, 0, 1))

func _begin(d: float) -> void:
	st = "atk"; t = 0; done = false; act = K.act; wt = K.wt
	if kind == "boss": _pick(d)
	elif kind == "brute":
		var c := p + Vector2(sin(a), cos(a)) * 2.1; g.strike(c, 2.6, wt * .52, dmg, func(): g.fx.burst("dust", Vector3(c.x, .3, c.y)); g.fx.shake = maxf(g.fx.shake, .3); g.sfx("boom", -6), self)

func _strike(d3: Vector2, d: float) -> void:
	if kind == "cult": g.shoot(p + Vector2(sin(a), cos(a)) * .8, atan2(d3.x, d3.y), 8.5, dmg, false, self); g.sfx("fire", -6)
	elif kind != "brute":
		g.sfx("swing%d" % (randi() % 3), -10)
		if kind == "skel": g.fx.slash(p, a, 1.9, Color(.55, .5, .45, .5))
		if d < K.rg + g.P.r + .5 and absf(angle_difference(a, atan2(d3.x, d3.y))) < 1.1: g.hurt(dmg, self)

func _pick(d: float) -> void:
	var low := hp / hpm
	if (low < .66 and phase == 0) or (low < .33 and phase == 1):
		phase += 1; mode = "summon"; act = "cast"; wt = 1.6; g.sfx("roar"); g.fx.shake = .6; rig.par("tint", Color(1, .25, .05, .3 * phase)); return
	mode = "slam" if d < 5.5 and randf() < .55 else ["rain", "nova", "rain", "nova", "slam"][randi() % 5]; act = "over" if mode == "slam" else "cast"
	wt = {slam = 1.7, rain = 1.7, nova = 1.3}[mode] * (.8 if phase > 1 else 1.0)
	if mode == "slam": var c := p; g.strike(c, 6.0, wt * .52, dmg * 1.5, func(): g.fx.boom(c, 6); g.sfx("boom"), self)

func _boss(k: float, dt: float) -> void:
	if mode == "rain" and k < .75:
		rain -= dt
		if rain <= 0:
			rain = .17 if phase > 1 else .26; var c: Vector2 = g.P.p + (Vector2.ZERO if randf() < .35 else Vector2.from_angle(randf() * TAU) * randf() * 3.4)
			g.fx.get_tree().create_timer(.5, false).timeout.connect(func(): g.fx.meteor(c, .45)) if g.live else null
			g.strike(c, 1.9, .95, dmg, func(): g.fx.boom(c, 1.9); g.sfx("boom", -5), self)
	if k >= .5 and not done:
		done = true
		if mode == "nova":
			var n := 22 if phase > 1 else 15; var o := randf() * TAU
			for i in n: g.shoot(p, o + float(i) / n * TAU, 7.5, dmg * .8, false, self)
			g.sfx("fire"); g.fx.flash(p, Fx.FIRE, 9); g.fx.ring(p, 4, Fx.FIRE)
		elif mode == "summon":
			g.say("「起身，我的羔羊。」")
			for i in 4 + phase * 2: g.raise(g.D.resolve(p + Vector2.from_angle(i / float(4 + phase * 2) * TAU) * 5, .5), lv - 2)
			g.sfx("boom")
