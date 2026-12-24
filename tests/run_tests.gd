extends SceneTree
## 執行：tests/run.sh（各段平行）。單段：godot --headless --script res://tests/run_tests.gd -- unit 或 -- run=1001
var fails := 0
var rs := 0
func ok(c: bool, n: String) -> void:
	print(("PASS  " if c else "FAIL  ") + n)
	if not c: fails += 1
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var extra := OS.get_cmdline_user_args(); rs = int(extra[1]) if extra.size() > 1 else randi() % 100000; seed(rs)  # 第二個參數可重現某次亂數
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
	# 碰撞：任何落點修正後都要在地板上（曾把 Boss 從牆角推到房間外）
	var dd := Dungeon.new(1001); dd.finish(); var out := 0; var rr := RandomNumberGenerator.new(); rr.seed = 3
	for R in dd.rooms: for k in 400:
		var q := Vector2(R.rect.position) * 4 + Vector2(rr.randf_range(-2, R.rect.size.x * 4 + 2), rr.randf_range(-2, R.rect.size.y * 4 + 2)); if not dd.open_at(dd.resolve(q, .5)): out += 1
	ok(out == 0, "碰撞修正不會把角色推出牆外")
	# 模型：左右肢體不可互相夾帶（曾因鏡像保留原件而多出一隻手腳）
	var limb := 0
	for n in ["hero", "skel", "ghoul", "cult", "brute", "boss"]:
		var A := MeshLib.get_mesh(n, true).surface_get_arrays(0); var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var B: PackedInt32Array = A[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = A[Mesh.ARRAY_WEIGHTS]
		for i in V.size():
			if absf(V[i].x) < .06: continue
			for k in 4:
				if W[i * 4 + k] > .5 and ((B[i * 4 + k] in [3, 4, 7, 8] and V[i].x < 0) or (B[i * 4 + k] in [5, 6, 9, 10] and V[i].x > 0)): limb += 1
	ok(limb == 0, "六個角色都只有兩手兩腳")
	# 地城：可重現、全連通
	var bad := 0
	for sd in 40:
		var d := Dungeon.new(sd); d.finish(); d.update_flow(d.start, 100000)
		for R in d.rooms: if d.flow[int(R.c.y) * Dungeon.W + int(R.c.x)] == 0: bad += 1
		if d.rooms.size() < 7 or d.start_room == d.boss_room: bad += 1
	ok(bad == 0, "40 個 seed 的房間全部連通"); ok(Dungeon.new(77).floor_cells == Dungeon.new(77).floor_cells and Dungeon.new(77).floor_cells != Dungeon.new(78).floor_cells, "同 seed 可重現")

func _press(n: Node, t: String) -> void:
	for b: Button in n.find_children("*", "Button", true, false):
		if not b.disabled and not b.is_queued_for_deletion() and b.text.begins_with(t): b.pressed.emit(); return
	ok(false, "找不到可按的按鈕：" + t)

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
		# 真實輸入事件與磁碟存檔（獨立檔名，不碰玩家進度）
	if not full:
		var kd := InputEventKey.new(); kd.physical_keycode = KEY_D; kd.pressed = true; Input.parse_input_event(kd); Input.flush_buffered_events(); var p0 := P.p
		for k in 8: g.step(dt)
		ok(P.p.x > p0.x + .3 and P.p.y < p0.y - .3, "D 鍵朝畫面右方移動"); kd = kd.duplicate(); kd.pressed = false; Input.parse_input_event(kd); Input.flush_buffered_events()
		var sp := InputEventKey.new(); sp.physical_keycode = KEY_SPACE; sp.pressed = true; P.act = ""; P.cd.fill(0.0); g._unhandled_input(sp); ok(P.act == "roll", "空白鍵閃避"); for k in 20: g.step(dt)
		p0 = P.p; var to := Vector2(g.D.nearest_open(p0 + Vector2(-2, 1))) + Vector2(.5, .5); P.go_to(to); for k in 75: g.step(dt)
		if P.p.distance_to(to) >= .5: print("      點擊：起點 %s 目標 %s 現在 %s goal=%s act=%s path=%s wish=%s 附近=%s" % [p0, to, P.p, P.goal, P.act, P.path, g.wish(), g.D.solids.filter(func(s): return Vector2(s.x, s.y).distance_to(p0) < 4)])
		ok(P.p.distance_to(to) < .5, "點擊移動抵達目標")
		g.SAVE = "user://test_save.dat"; g.can_save = true; g.S.lvl = 7; g.S.ash = 123; g.save(); var want := str(g.S); g.S = Data.fresh(); g._load(); ok(str(g.S) == want and g.S.lvl == 7, "存檔寫入磁碟後可讀回")
		var f := FileAccess.open(g.SAVE, FileAccess.WRITE); f.store_string("x"); f.close(); g.S = Data.fresh(); g._load(); ok(g.S.lvl == 1 and FileAccess.file_exists(g.SAVE + ".bad"), "損毀存檔會備份且不當機")
		DirAccess.remove_absolute(g.SAVE); DirAccess.remove_absolute(g.SAVE + ".bad"); g.can_save = false; g.S.seed = 1001
	# 介面按鈕：走玩家真正會按的路徑
	if not full:
		var ui: Ui = g.ui; g.S = Data.fresh(); g.S.seed = 1001; g.S.ash = 999; var rg := RandomNumberGenerator.new(); rg.seed = 4
		for i in 6: g.S.bag.append(Data.make_item(rg, 8, [0, 1, 2, 3, 2, 1][i], ["helm", "chest", "glove", "boot", "helm", "ring"][i]))
		ui.toggle(ui.inv); await process_frame; ok(g.paused, "開啟行囊會暫停"); var it2: Dictionary = g.S.bag[3]
		ui._click(it2, ""); await process_frame; ui._click(it2, ""); await process_frame; ok(is_same(g.S.eq.boot, it2) and g.S.bag.size() == 5, "點兩下裝備物品")
		ui._click(it2, "boot"); await process_frame; await process_frame; _press(ui.detail, "強化"); await process_frame; ok(it2.up == 1 and g.S.ash < 999, "強化按鈕")
		var a0: int = g.S.ash; ui._salvage(g.S.bag[2]); await process_frame; ok(g.S.ash > a0 and g.S.bag.size() == 4, "分解單件"); ui._salvage_low(); await process_frame; ok(g.S.bag.size() == 1 and g.S.bag[0].r == 2, "批次分解只留稀有以上")
		g.S.pts = 2; ui.toggle(ui.tree); await process_frame; _press(ui.tnodes, "強化"); await process_frame; await process_frame; _press(ui.tnodes, "學習"); await process_frame
		ok(g.S.pts == 0 and g.S.rank.reduce(func(a, b): return a + b) + g.S.pas.reduce(func(a, b): return a + b) == 5, "技能樹按鈕會花點數升級")
		ui.toggle(ui.menu); var sl := ui.menu.find_children("*", "HSlider", true, false); sl[0].value = .3; sl[1].value = .8; ok(is_equal_approx(g.S.vol, .3) and is_equal_approx(root.scaling_3d_scale, .8), "設定滑桿生效")
		var rb: Button = ui.menu.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("重新開始"))[0]; g.S.lvl = 9; rb.pressed.emit(); ok(g.S.lvl == 9, "重新開始需二次確認"); rb.pressed.emit(); await process_frame
		ok(g.S.lvl == 1 and not g.paused and is_equal_approx(g.S.vol, .3), "重新開始清除進度並保留設定")
		var mb := InputEventMouseButton.new(); mb.button_index = MOUSE_BUTTON_LEFT; mb.pressed = true; g._unhandled_input(mb); ok(g.hold_l, "左鍵按下被接收"); g.hover = null; P.tgt = null; P.loot = null; g.aim = P.p + Vector2(0, 2); var q0 := P.p
		for k in 10: g.step(dt)
		mb = mb.duplicate(); mb.pressed = false; g._unhandled_input(mb); ok(P.p.distance_to(q0) > .5 and not g.hold_l, "按住左鍵朝游標移動")
		g.S.seed = 1001; g.S.scale = .67; g.apply_settings(); g.enter()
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
		# 打擊感：重擊頓幀較長、輕擊不可連續觸發、敵人有受擊反應
	if not full:
		var e: Enemy = g.spawn("skel", P.p + Vector2(0, 1.5), 1); e.hp = 1e6; g.ST.crit = 0.0; g.stop = 0; g.stop_cd = 0; g.heavy_cd = 0; g.hit(e, 1, {w = 1.0}); var light: float = g.stop; g.stop = 0; g.hit(e, 1, {w = 1.0}); var again: float = g.stop; g.hit(e, 1, {w = 2.0}); var hv: float = g.stop; g.stop = 0; g.hit(e, 1, {w = 2.0}); again += g.stop
		ok(light > 0 and again == 0 and hv > light and e.jolt > 1 and e.stun > 0, "頓幀分輕重且不會連鎖"); g.stop = 0; e.rig.queue_free(); g.foes.erase(e)
		var early := 0; var late := 0
		for sd in [1001, 2002, 3003]:
			g.S.seed = sd; g.enter()
			for f in g.foes:
				if f.kind == "brute":
					if g.D.rooms[g.D.room_at(f.p)].dist <= 2: early += 1
					else: late += 1
			if g.D.rooms[g.D.start_room].dist != 0: early += 1
		ok(early == 0 and late > 0, "前兩區沒有大型敵人，之後才出現"); g.S.seed = 1001; g.enter()
		var far := 0
		for i in 400:
			var rm: Dictionary = g.D.rooms[i % g.D.rooms.size()]; var it := Data.make_item(g.rng, 1, 0, "ring"); g.drop(it, rm.c + Vector2.from_angle(i * 2.4) * (i % 9)); var x: Dictionary = g.drops.pop_back(); x.n.queue_free()
			var oc: Vector2i = g.D.nearest_open(x.p); if (Vector2(oc) + Vector2(.5, .5)).distance_to(x.p) > .71: far += 1
		ok(far == 0, "掉落物一律在走得到的位置")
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
		if not g.boss.dead: print("      卡住：rng=%d 主角 %s 動作=%s 目標=%s 路徑=%s 戰利品=%s 探索目標=%d 聖印 %d/%d 聖壇=%s 可見敵人=%s" % [rs, P.p, P.act, P.goal, P.path, P.loot.p if P.loot else null, bot.goal, g.seals, g.need, g.level.shrine.get("state"), g.foes.filter(func(e): return not e.dead and e.p.distance_to(P.p) < 16).map(func(e): return [e.kind, e.p, e.st, e.hp])])
		ok(g.boss.dead, "seed %d 可通關" % sd)
		if sd == 1001:
			for k in 2700:
				bot.think(dt); g.step(dt)
				if P.dead: g.revive()
				if g.S.tier == 2: break
			if g.S.tier != 2: print("      血門：rng=%d 主角 %s 門 %s 目標=%s 戰利品=%s 路徑=%s 聖壇=%s 敵=%s 死=%s" % [rs, P.p, g.portal, P.goal, P.loot.p if P.loot else null, P.path, g.level.shrine.get("state"), [P.tgt.kind, P.tgt.p, g.D.los(P.p, P.tgt.p)] if P.tgt else null, P.dead])
			ok(g.S.tier == 2, "血門通往世界層級 2")
	g.queue_free()
