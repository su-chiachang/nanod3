extends SceneTree
## 介面截圖：標題、行囊、技能樹、選單、死亡。執行：godot --script res://tools/ui_shots.gd
func _initialize() -> void: run.call_deferred()
func shot(n: String) -> void:
	for i in 12: await process_frame
	root.get_texture().get_image().save_jpg("res://reports/screenshots/ui_%s.jpg" % n, .9)
func run() -> void:
	var g = load("res://scenes/main.tscn").instantiate(); root.add_child(g); g.can_save = false
	await create_timer(1.0).timeout; await shot("title"); g.start_game()
	var r := RandomNumberGenerator.new(); r.seed = 9; g.S.lvl = 12; g.S.pts = 3; g.S.ash = 140
	for k in Data.SLOTS: g.S.eq[k] = Data.make_item(r, 12, 1 + r.randi() % 3, k)
	for i in 17: g.S.bag.append(Data.make_item(r, 14, Data.roll_rarity(r, 2)))
	g.ST = Data.stats(g.S); g.ui.toggle(g.ui.inv); g.ui.sel = g.S.bag[2]; g.ui.draw_inv(); await shot("inventory")
	g.ui.toggle(g.ui.tree); await shot("skills"); g.ui.toggle(g.ui.menu); await shot("menu"); g.ui.toggle(g.ui.menu)
	g.ui.show_dead(); await shot("dead"); quit()
