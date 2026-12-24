class_name Player extends RefCounted
## 主角：移動、攻擊、六個技能、閃避與藥水。
var g; var rig: Rig; var p := Vector2.ZERO; var a := PI; var r := .5
var hp := 1.0; var fury := 40.0; var pots := 4; var cd: Array[float] = [0, 0, 0, 0, 0, 0, 0, 0]
var act := ""; var t := 0.0; var dur := 0.0; var prev := 0.0; var combo := 0; var from := Vector2.ZERO; var to := Vector2.ZERO
var goal = null; var path := PackedVector2Array(); var tgt: Enemy = null; var loot = null
var inv := 0.0; var guard := 0.0; var run := 0.0; var spin := 0.0; var wt := 0.0; var y := 0.0; var dead := false; var dt_dead := 0.0; var ft := 0.0; var met := {}; var repath := 0.0; var foot := 0.0

func _init(game) -> void: g = game; rig = Rig.new("hero", 1.04)
func spawn(at: Vector2) -> void:
	p = at; a = 0; hp = g.ST.life; fury = 40; pots = maxi(pots, 4); act = ""; goal = null; tgt = null; loot = null; path.clear(); dead = false; y = 0; met = {}; inv = 2; rig.skel.rotation.x = 0; rig.skel.position.y = 0; cd.fill(0.0)
func rank(i: int) -> float: return (1.0 + .18 * (g.S.rank[i] - 1)) * (1.0 + g.ST.skill / 100.0 if i >= 2 else 1.0)
func dir() -> Vector2: return Vector2(sin(a), cos(a))
func face(q: Vector2) -> void: a = atan2(q.x - p.x, q.y - p.y)

func cast(i: int, at: Vector2) -> void:
	if dead or cd[i] > 0: return
	if i > 1 and i < 6 and g.S.rank[i] == 0: g.say("", Data.SKILLS[i].n + "尚未解鎖，按 K 學習"); return
	if i == 7:
		if pots <= 0 or hp >= g.ST.life: return
		pots -= 1; cd[7] = 1; hp = minf(g.ST.life, hp + g.ST.life * .45); g.sfx("potion"); g.fx.burst("heal", Vector3(p.x, 1, p.y)); return
	if act not in ["", "slash", "whirl"]: return
	var c: float = Data.SKILLS[i].cd * (1.0 - g.ST.cdr / 100.0)
	if i == 6:
		var m: Vector2 = g.wish(); a = atan2(m.x, m.y) if m != Vector2.ZERO else atan2(at.x - p.x, at.y - p.y); _start("roll", .36); inv = .42; cd[6] = c; goal = null; tgt = null; g.sfx("swing0"); return
	face(at); goal = null; tgt = null; loot = null; cd[i] = c
	match i:
		2: _start("wave", .42)
		3: from = p; to = g.D.resolve(p + dir() * minf(9, p.distance_to(at)), r); if g.D.blocked(floori(to.x), floori(to.y)): to = Vector2(g.D.nearest_open(to)) + Vector2(.5, .5)
	if i == 3: _start("leap", .55); g.sfx("swing2")
	if i == 4: _start("nova", .45)
	if i == 5: _start("met", .6); met = {t = 4.0, n = 0.0, c = at}
func _start(n: String, d: float) -> void: act = n; t = 0; prev = 0; dur = d
func swing() -> void: combo += 1; _start("slash", (.52 if combo % 3 == 0 else .42) / (1.0 + g.ST.aspd / 100.0))
func _at(f: float) -> bool: return prev < f * dur and t >= f * dur

func go_to(q: Vector2) -> void:
	goal = q; path.clear()
	if not g.D.los(p, q): path = g.D.path(p, q)
func _toward(q: Vector2) -> Vector2:
	if path.size() and p.distance_to(path[0]) < .6: path.remove_at(0)
	return ((path[0] if path.size() else q) - p).normalized()

func step(dt: float) -> void:
	for i in 8: cd[i] = maxf(0, cd[i] - dt)
	inv = maxf(0, inv - dt); if goal != null: repath = maxf(0, repath - dt)
	guard = maxf(0, guard - dt)
	if dead: dt_dead += dt; var q := smoothstep(0, .6, dt_dead); rig.skel.rotation.x = -q * PI / 2; rig.skel.position.y = q * .18; rig.pose(dt, 0, "dead", 0, g.time); return
	hp = minf(g.ST.life, hp + g.ST.life * .005 * dt); var pact := ""; var k := 0.0; var moving := 0.0; var sp: float = 6.4 * (1.0 + g.ST.mspd / 100.0); var mv: Vector2 = g.wish()
	if met: _meteors(dt)
	if g.hold_r and act == "" and fury >= 8: _start("whirl", 1e9); wt = 0
	if act != "":
		prev = t; t += dt; k = t / dur
		match act:
			"slash":
				var big := combo % 3 == 0; pact = "over" if big else "swing_r" if combo % 3 == 1 else "swing_l"
				if _at(.52 if big else .45): _hit_arc(big)
				if _at(.2): g.sfx("swing%d" % (combo % 3), 1.0 if big else 0.0)
				p = g.D.resolve(p + dir() * dt * (7.5 if big else 5.0) * (1.0 if k > .25 and k < .5 else .1), r)  # 出刀瞬間踏步
			"wave": pact = "swing_r"; if _at(.4): _wave(rank(2)); g.sfx("fire"); g.fx.flash(p, Fx.FIRE, 5)
			"nova": pact = "cast"; if _at(.45): _nova()
			"met": pact = "cast"
			"leap":
				pact = "over"; var q := clampf(k, 0, 1); p = from.lerp(to, q); y = sin(q * PI) * 2.6
				if k >= 1: y = 0; _slam(3.6, 2.4); if g.ST.pw.has("helm"): g.later(.38, _slam.bind(5.2, 1.5))
			"roll":
				pact = "roll"; p = g.D.resolve(p + dir() * dt * 15, r); ft -= dt
				if g.ST.pw.has("boot") and ft <= 0: ft = .07; g.burn(p)
			"whirl":
				pact = "spin"; fury -= 24 * dt; spin += dt * 17; wt -= dt
				if wt <= 0:
					wt = .24; g.sfx("swing%d" % (randi() % 3), -4); g.fx.slash(p, a + spin, 3, Color(1, .36, .14), true); g.fx.slash(p, a + spin + PI, 3, Color(1, .6, .28), true)
					for e in g.near(p, 2.8): g.hit(e, .62 * rank(1), {kb = -3.0 if g.ST.pw.has("glove") else .6, w = .5})
				var q: Vector2 = mv if mv != Vector2.ZERO else (g.aim - p).normalized() if g.aim.distance_to(p) > .6 else Vector2.ZERO
				p = g.D.resolve(p + q * sp * .8 * dt, r)
				if not g.hold_r or fury <= 0: t = dur
		if t >= dur: act = ""; spin = 0
	else:
		var d := Vector2.ZERO
		if g.hold_l:
			if mv != Vector2.ZERO or g.stand: face(g.aim); swing()
			elif (tgt and not tgt.dead) or loot: pass
			elif g.hover: tgt = g.hover; path.clear()
			elif goal == null or goal.distance_to(g.aim) > .7: go_to(g.aim)
		if mv != Vector2.ZERO: d = mv; goal = null; tgt = null; loot = null; path.clear()
		elif tgt:
			var q := tgt.p.distance_to(p)
			if tgt.dead: tgt = null
			elif q < tgt.r + 1.75:
				face(tgt.p); swing()
				if not g.hold_l: tgt = null
			else:
				repath -= dt
				if repath <= 0: repath = .3; path = PackedVector2Array() if g.D.los(p, tgt.p) else g.D.path(p, tgt.p)
				d = _toward(tgt.p)
		elif loot:
			if not g.drops.has(loot): loot = null
			elif p.distance_to(loot.p) < 1.4: g.take(loot); loot = null
			else:
				repath -= dt
				if repath <= 0: repath = .4; path = PackedVector2Array() if g.D.los(p, loot.p) else g.D.path(p, loot.p)
				d = _toward(loot.p)
		elif goal != null:
			if p.distance_to(goal) < .25 and path.is_empty(): goal = null
			else: d = _toward(goal)
		if d != Vector2.ZERO and act == "":
			var o := p; p = g.D.resolve(p + d * sp * dt, r); a = lerp_angle(a, atan2(d.x, d.y), 1.0 - exp(-dt * 16)); moving = 1
			if goal != null and p.distance_to(o) < sp * dt * .15:
				if repath <= 0: repath = 1.0; path = g.D.path(p, goal)  # 被擋住先重新找路，仍不行才放棄
				else: goal = null; path.clear()
	run += (moving - run) * (1.0 - exp(-dt * 14)); rig.ph += dt * 11.5 * run
	if moving > 0: foot += dt; if foot > .28: foot = 0; g.sfx("step", -12)
	rig.position = Vector3(p.x, y, p.y); rig.rotation.y = a + spin; rig.pose(dt, run, pact, k, g.time); rig.par("flash", 0.0)

func _hit_arc(big: bool) -> void:
	g.fx.slash(p, a, 3.2 if big else 2.8, Color(1, .52, .22), combo % 3 == 2, 0.0 if big else .12); var n := 0
	for e in g.near(p, 2.5):
		if absf(angle_difference(a, atan2(e.p.x - p.x, e.p.y - p.y))) < 1.25: g.hit(e, (1.5 if big else 1.0) * rank(0), {kb = 6.0 if big else 2.5, w = 2.0 if big else 1.0}); n += 1
	if n: fury = minf(100, fury + (7 + n * 2) * (1.0 + g.ST.fury / 100.0)); g.fx.shake = maxf(g.fx.shake, .07)
	if big and g.ST.pw.has("weapon"): _wave(.6); g.sfx("fire", -6)
func _wave(m: float) -> void: g.shoot(p + dir(), a, 19, 1.9 * m, true, null)
func _slam(rad: float, m: float) -> void:
	g.fx.boom(p, rad); g.fx.burst("dust", Vector3(p.x, .3, p.y)); g.sfx("boom")
	for e in g.near(p, rad): g.hit(e, m * rank(3), {kb = 6.0, stun = 1.4, w = 2.0})
func _nova() -> void:
	g.sfx("ice"); g.fx.boom(p, 5.5, true)
	for e in g.near(p, 5.5): g.hit(e, 1.1 * rank(4), {kb = 1.0}); e.frz = 1.0 if e.kind == "boss" else 2.5
func _meteors(dt: float) -> void:
	met.t -= dt; met.n -= dt
	if met.n <= 0:
		met.n = .2; var c: Vector2 = met.c + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 5; g.fx.meteor(c, .5)
		g.later(.5, func(): g.fx.boom(c, 2.4); g.sfx("boom", -6); for e in g.near(c, 2.4): g.hit(e, 2.3 * rank(5), {kb = 4.0}))
	if met.t <= 0: met = {}
