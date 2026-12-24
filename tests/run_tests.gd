extends SceneTree
## 執行：tests/run.sh（各段平行）。單段：godot --headless --script res://tests/run_tests.gd -- unit 或 -- run=1001
var fails := 0
func ok(c: bool, n: String) -> void:
	print(("PASS  " if c else "FAIL  ") + n)
	if not c: fails += 1
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var arg: String = (OS.get_cmdline_user_args() + PackedStringArray(["unit"]))[0]; var full := arg.begins_with("run=")
	if not full: _data()
	await _game(arg, full)
	print("結果 %s：%s" % [arg, "全部通過" if fails == 0 else "%d 項失敗" % fails]); await process_frame; quit(1 if fails else 0)

func _data() -> void:
	# 資料與數值
	var r := RandomNumberGenerator.new(); r.seed = 5; var S := Data.fresh(); var a := Data.stats(S); S.eq.chest = Data.make_item(r, 10, 3, "chest"); var b := Data.stats(S)
	ok(b.dr > a.dr and b.pw.has("chest"), "裝備影響屬性，傳奇帶有威能"); S.eq.chest.up = 5; ok(Data.stats(S).dr > b.dr, "強化提升屬性")
	var cnt := [0, 0, 0, 0]; for i in 20000: cnt[Data.roll_rarity(r, 1)] += 1
	ok(cnt[1] > cnt[2] * 2 and cnt[1] > cnt[2] and cnt[2] > cnt[3] and cnt[3] > 300, "稀有度分布 %s" % [cnt])
	var it := Data.make_item(r, 30, 3); ok(it.st.size() == 5, "傳奇裝備有 5 條屬性")
	ok(Data.migrate({v = 99}).is_empty() and Data.migrate("壞檔").is_empty(), "拒絕未知版本與損毀存檔"); var old := Data.fresh(); old.erase("ash"); old.lvl = 9; var m := Data.migrate(old); ok(m.lvl == 9 and m.ash == 0, "缺欄位存檔可補齊")
	ok(str(bytes_to_var(var_to_bytes(S))) == str(S), "存檔往返一致")
	# 地城：可重現、全連通
	var bad := 0
	for sd in 40:
		var d := Dungeon.new(sd); d.finish(); d.update_flow(d.start, 100000)
		for R in d.rooms: if d.flow[int(R.c.y) * Dungeon.W + int(R.c.x)] == 0: bad += 1
		if d.rooms.size() < 7 or d.start_room == d.boss_room: bad += 1
	ok(bad == 0, "40 個 seed 的房間全部連通"); ok(Dungeon.new(77).floor_cells == Dungeon.new(77).floor_cells and Dungeon.new(77).floor_cells != Dungeon.new(78).floor_cells, "同 seed 可重現")

func _game(arg: String, full: bool) -> void:
	var g = load("res://scenes/main.tscn").instantiate(); root.add_child(g); await process_frame; g.set_process(false); g.started = true; g.can_save = false
	var P: Player = g.P; var dt := 1.0 / 30.0
	if not full:
		var blk := 0; for sd in 8:
			g.S.seed = sd * 37; g.enter(); g.D.update_flow(P.p, 100000)
			for R in g.D.rooms: var q: Vector2i = g.D.nearest_open(R.c); if g.D.flow[q.y * Dungeon.W + q.x] == 0: blk += 1
		ok(blk == 0, "擺放場景物後仍可抵達所有房間")
		g.S.seed = 1001; g.enter(); for e in g.foes: g.world.remove_child(e.rig); e.rig.free()
		g.foes.clear(); g.boss = g.spawn("boss", Vector2(-50, -50), 1)
		# 六種技能都能造成傷害
		g.S.rank = [1, 1, 1, 1, 1, 1]; g.ST = Data.stats(g.S)
		for i in 6:
			var e: Enemy = g.spawn("brute", P.p + Vector2(0, 2.0), 1); e.hp = 1e6; e.stun = 99; P.cd.fill(0.0); P.fury = 100; P.act = ""; P.inv = 99; g.aim = e.p
			if i == 0: P.tgt = e
			elif i == 1: g.hold_r = true
			else: P.cast(i, e.p)
			for k in (160 if i == 5 else 40): g.step(dt)
			g.hold_r = false; P.tgt = null; ok(e.hp < 1e6, "技能「%s」命中" % Data.SKILLS[i].n); e.rig.queue_free(); g.foes.erase(e); for k in 30: g.step(dt)
		P.inv = 0; var hp0 := P.hp; g.hurt(10, null); ok(P.hp < hp0, "主角會受傷"); P.cd.fill(0.0); P.act = ""; P.cast(6, P.p + Vector2(0, 3)); hp0 = P.hp; g.hurt(10, null); ok(P.hp == hp0, "閃避期間無敵")
		# 30 名敵人同時交戰
		g.S.lvl = 6; g.ST = Data.stats(g.S); P.spawn(g.D.rooms[g.D.boss_room].c); for i in 30: g.raise(g._around(P.p, 9), 2)
		var bot := Bot.new(g, PackedStringArray()); g.bot = bot; var t0 := Time.get_ticks_usec(); var n := 0; while n < 1500 and g.foes.any(func(e): return not e.dead and e != g.boss) and not P.dead: bot.think(dt); g.step(dt); n += 1
		print("      30 敵戰鬥 %.1f 秒，邏輯平均 %.2f ms/幀，死亡=%s" % [n * dt, (Time.get_ticks_usec() - t0) / 1000.0 / n, P.dead]); ok(g.kills >= 25 or P.dead, "30 敵群戰能進行到分出勝負")
	# 機器人從 1 級打完整座地城
	else:
		var sd := int(arg.get_slice("=", 1)); var bot: Bot; g.S = Data.fresh(); g.S.seed = sd; g.ST = Data.stats(g.S); g.enter(); bot = Bot.new(g, PackedStringArray()); g.bot = bot; var deaths := 0; var sim := 0.0; var total: int = g.foes.size()
		while sim < 2400 and not g.boss.dead:
			bot.think(dt); g.step(dt); sim += dt
			if P.dead: deaths += 1; g.revive(); g.bot.goal = -1
			if int(sim / dt) % 300 == 0: await process_frame
		print("      seed %d：%.1f 分鐘，等級 %d，擊殺 %d/%d，死亡 %d，傳奇 %d，探索 %d/%d" % [sd, sim / 60, g.S.lvl, g.kills, total, deaths, g.S.eq.values().filter(func(i): return i.r == 3).size(), g.explored.size(), g.D.rooms.size()])
		ok(g.boss.dead, "seed %d 可通關" % sd)
		if sd == 1001:
			for k in 900: bot.think(dt); g.step(dt); if g.S.tier == 2: break
			ok(g.S.tier == 2, "血門通往世界層級 2")
	g.queue_free()
