extends SceneTree

func _initialize() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	scene.reset_world()
	scene.player_pos = scene.home_sleep_rect().get_center()
	var start_day = scene.day
	scene.interact()
	if scene.day != start_day + 1:
		push_error("Expected interacting at HOME sleep marker to advance the day")
	scene.player_pos = Vector2(9 * scene.TILE, 16 * scene.TILE)
	scene.facing = Vector2.DOWN
	scene.selected_slot = 0
	scene.interact()
	scene.selected_slot = 2
	scene.interact()
	scene.selected_slot = 1
	scene.interact()
	scene.sleep_until_morning()
	scene.player_pos = Vector2(9 * scene.TILE, 16 * scene.TILE)
	scene.selected_slot = 1
	scene.interact()
	scene.sleep_until_morning()
	scene.player_pos = Vector2(9 * scene.TILE, 16 * scene.TILE)
	scene.selected_slot = 1
	scene.interact()
	scene.sleep_until_morning()
	scene.player_pos = Vector2(9 * scene.TILE, 16 * scene.TILE)
	scene.selected_slot = 0
	scene.interact()
	if scene.crops["Parsnip"] < 1:
		push_error("Expected harvest to add a parsnip")
	scene.player_pos = scene.npc_pos()
	scene.interact()
	if not scene.mara_quest_done or scene.money <= 80:
		push_error("Expected Mara quest to reward first parsnip")
	scene.buy_seed("Turnip")
	if scene.seeds["Turnip"] < 1:
		push_error("Expected shop purchase to add turnip seed")
	scene.forage_inventory["Berry"] = 2
	scene.player_pos = scene.shipping_bin_rect().get_center()
	scene.ship_crops()
	if scene.forage_inventory["Berry"] != 0:
		push_error("Expected shipping to clear forage inventory")
	print("FARM_SMOKE day=%d money=%d parsnip_seeds=%d turnip_seeds=%d" % [scene.day, scene.money, scene.seeds["Parsnip"], scene.seeds["Turnip"]])
	quit()
