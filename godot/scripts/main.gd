extends Node2D

const SCREEN_SIZE = Vector2(1280, 720)
const TILE = 32
const MAP_W = 48
const MAP_H = 34
const WORLD_SIZE = Vector2(MAP_W * TILE, MAP_H * TILE)
const PLAYER_SPEED = 185.0
const DAY_START = 6 * 60
const DAY_END = 26 * 60
const CROP_DATA = {
	"Parsnip": {"grow_days": 3, "seed_price": 20, "sell_price": 45, "color": Color("#f2e9c5")},
	"Turnip": {"grow_days": 4, "seed_price": 35, "sell_price": 85, "color": Color("#d9b7f2")},
	"Bean": {"grow_days": 5, "seed_price": 50, "sell_price": 130, "color": Color("#79d184")},
}
const FORAGE_DATA = {
	"Berry": {"sell_price": 18, "color": Color("#c44270")},
	"Mushroom": {"sell_price": 32, "color": Color("#d1b58c")},
}

var camera = Vector2.ZERO
var player_pos = Vector2(14 * TILE, 18 * TILE)
var facing = Vector2.DOWN
var selected_slot = 0
var tools = ["Hoe", "Water", "Parsnip", "Turnip", "Bean"]
var money = 80
var max_stamina = 100
var stamina = 100
var seeds = {}
var crops = {}
var forage_inventory = {}
var friendship = 0
var mara_quest_done = false
var day = 1
var minutes = DAY_START
var minute_tick = 0.0
var anim_time = 0.0
var walk_phase = 0.0
var player_moving = false
var message = "A fresh field. Till soil, plant seeds, water daily, then harvest."
var message_timer = 5.0
var shop_open = false
var dialog_open = false
var dialog_text = ""
var plots = {}
var forage_spots: Array = []
var action_pops: Array = []
var blocked_rects = []

func _ready() -> void:
	randomize()
	reset_world()
	set_process(true)
	set_process_input(true)

func reset_world() -> void:
	player_pos = Vector2(14 * TILE, 18 * TILE)
	facing = Vector2.DOWN
	selected_slot = 0
	money = 80
	stamina = max_stamina
	seeds = {"Parsnip": 6, "Turnip": 0, "Bean": 0}
	crops = {"Parsnip": 0, "Turnip": 0, "Bean": 0}
	forage_inventory = {"Berry": 0, "Mushroom": 0}
	friendship = 0
	mara_quest_done = false
	day = 1
	minutes = DAY_START
	anim_time = 0.0
	walk_phase = 0.0
	action_pops.clear()
	plots.clear()
	forage_spots.clear()
	blocked_rects = [
		Rect2(6 * TILE, 4 * TILE, 7 * TILE, 5 * TILE),
		Rect2(30 * TILE, 6 * TILE, 9 * TILE, 6 * TILE),
		Rect2(8 * TILE, 12 * TILE, 4 * TILE, 2 * TILE),
		Rect2(38 * TILE, 16 * TILE, 3 * TILE, 3 * TILE),
	]
	spawn_forage()
	set_message("Day 1. Start with the hoe, plant parsnips, water them, then sleep.")
	update_camera()

func _process(delta: float) -> void:
	anim_time += delta
	if not shop_open and not dialog_open:
		update_player(delta)
		update_clock(delta)
	update_action_pops(delta)
	message_timer = max(0.0, message_timer - delta)
	update_camera()
	queue_redraw()

func update_player(delta: float) -> void:
	var axis = Vector2.ZERO
	player_moving = false
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		axis.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		axis.x -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		axis.y += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		axis.y -= 1.0
	if axis.length() > 0.0:
		axis = axis.normalized()
		player_moving = true
		walk_phase += delta * 11.0
		if abs(axis.x) > abs(axis.y):
			facing = Vector2(sign(axis.x), 0)
		else:
			facing = Vector2(0, sign(axis.y))
		move_player(axis * PLAYER_SPEED * delta)

func update_clock(delta: float) -> void:
	minute_tick += delta
	while minute_tick >= 0.75:
		minute_tick -= 0.75
		minutes += 1
		if minutes >= DAY_END:
			sleep_until_morning()

func move_player(delta_pos: Vector2) -> void:
	var next = player_pos + Vector2(delta_pos.x, 0)
	if not player_collides(next):
		player_pos = next
	next = player_pos + Vector2(0, delta_pos.y)
	if not player_collides(next):
		player_pos = next
	player_pos.x = clamp(player_pos.x, 18.0, WORLD_SIZE.x - 18.0)
	player_pos.y = clamp(player_pos.y, 18.0, WORLD_SIZE.y - 18.0)

func player_collides(pos: Vector2) -> bool:
	var body = Rect2(pos - Vector2(11, 18), Vector2(22, 28))
	for rect in blocked_rects:
		if body.intersects(rect):
			return true
	return false

func update_action_pops(delta: float) -> void:
	for pop in action_pops:
		pop.life -= delta
		pop.pos.y -= delta * 16.0
	action_pops = action_pops.filter(func(pop): return pop.life > 0.0)

func update_camera() -> void:
	camera.x = clamp(player_pos.x - SCREEN_SIZE.x / 2.0, 0.0, max(0.0, WORLD_SIZE.x - SCREEN_SIZE.x))
	camera.y = clamp(player_pos.y - SCREEN_SIZE.y / 2.0, 0.0, max(0.0, WORLD_SIZE.y - SCREEN_SIZE.y))

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if shop_open and event.keycode >= KEY_1 and event.keycode <= KEY_3:
			buy_seed(CROP_DATA.keys()[event.keycode - KEY_1])
		elif event.keycode >= KEY_1 and event.keycode <= KEY_5:
			selected_slot = event.keycode - KEY_1
			if selected_slot < tools.size():
				set_message("Selected %s." % tools[selected_slot], 1.4)
		elif event.keycode == KEY_E or event.keycode == KEY_SPACE:
			interact()
		elif event.keycode == KEY_ESCAPE:
			shop_open = false
			dialog_open = false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if shop_open:
			handle_shop_click(event.position)
		else:
			interact_with_mouse()

func interact() -> void:
	if dialog_open:
		dialog_open = false
		return
	if shop_open:
		return
	var tile = facing_tile()
	if is_near_rect(shop_rect()):
		shop_open = true
		set_message("Seed counter opened.")
		return
	if is_near_rect(home_sleep_rect()):
		sleep_until_morning()
		return
	if is_near_rect(shipping_bin_rect()):
		ship_crops()
		return
	var forage_index = nearby_forage_index()
	if forage_index >= 0:
		collect_forage(forage_index)
		return
	if player_pos.distance_to(npc_pos()) < 70.0:
		dialog_open = true
		dialog_text = mara_dialog()
		return
	use_selected_tool(tile)

func interact_with_mouse() -> void:
	if dialog_open:
		dialog_open = false
		return
	var mouse_tile = hovered_tile()
	if is_farm_tile(mouse_tile) and tile_is_reachable(mouse_tile):
		face_tile(mouse_tile)
		use_selected_tool(mouse_tile)
		return
	interact()

func use_selected_tool(tile: Vector2i) -> void:
	if not tile_is_reachable(tile):
		set_message("Move closer.", 1.2)
		return
	if not is_farm_tile(tile):
		set_message("That spot is outside your field.", 1.8)
		return
	if stamina <= 0:
		set_message("Too tired. Sleep to recover stamina.", 2.0)
		return
	var key = tile_key(tile)
	if not plots.has(key):
		plots[key] = {"tilled": false, "watered": false, "crop": "", "age": 0}
	var plot = plots[key]
	match tools[selected_slot]:
		"Hoe":
			if plot.crop != "":
				set_message("Something is already growing there.", 1.6)
			else:
				if not spend_stamina(8):
					return
				plot.tilled = true
				plot.watered = false
				add_action_pop(tile_center(tile), "Tilled")
				set_message("Soil tilled.", 1.2)
		"Water":
			if plot.tilled:
				if not spend_stamina(5):
					return
				plot.watered = true
				add_action_pop(tile_center(tile), "Watered")
				set_message("Watered.", 1.0)
			else:
				set_message("Till the soil first.", 1.5)
		_:
			var crop_name = tools[selected_slot]
			if not CROP_DATA.has(crop_name):
				return
			if seeds[crop_name] <= 0:
				set_message("No %s seeds left. Buy more in town." % crop_name.to_lower(), 2.2)
			elif not plot.tilled:
				set_message("Seeds need tilled soil.", 1.8)
			elif plot.crop != "":
				set_message("That tile is already planted.", 1.8)
			else:
				if not spend_stamina(3):
					return
				plot.crop = crop_name
				plot.age = 0
				seeds[crop_name] -= 1
				add_action_pop(tile_center(tile), "Planted")
				set_message("%s planted." % crop_name, 1.4)
	if plot.crop != "" and plot.age >= int(CROP_DATA[plot.crop].grow_days):
		var harvested_crop = plot.crop
		plot.crop = ""
		plot.age = 0
		plot.tilled = true
		plot.watered = false
		crops[harvested_crop] += 1
		add_action_pop(tile_center(tile), "+%s" % harvested_crop)
		set_message("Harvested %s." % harvested_crop.to_lower(), 1.6)

func sleep_until_morning() -> void:
	for key in plots.keys():
		var plot = plots[key]
		if plot.crop != "" and plot.watered:
			plot.age += 1
		plot.watered = false
	day += 1
	minutes = DAY_START
	stamina = max_stamina
	player_pos = Vector2(10 * TILE, 10 * TILE)
	shop_open = false
	dialog_open = false
	spawn_forage()
	set_message("Day %d. Water crops again if they are still growing." % day, 3.0)

func ship_crops() -> void:
	var earned = 0
	for crop_name in crops.keys():
		earned += crops[crop_name] * int(CROP_DATA[crop_name].sell_price)
		crops[crop_name] = 0
	for item_name in forage_inventory.keys():
		earned += forage_inventory[item_name] * int(FORAGE_DATA[item_name].sell_price)
		forage_inventory[item_name] = 0
	if earned <= 0:
		set_message("Nothing to ship yet.", 1.6)
		return
	money += earned
	add_action_pop(shipping_bin_rect().get_center(), "+%dg" % earned)
	set_message("Shipped goods for %dg." % earned, 2.2)

func buy_seed(crop_name: String = "Parsnip") -> void:
	var price = int(CROP_DATA[crop_name].seed_price)
	if money < price:
		set_message("Not enough money.", 1.5)
		return
	money -= price
	seeds[crop_name] += 1
	add_action_pop(shop_rect().get_center(), "-%dg" % price)
	set_message("Bought %s seeds." % crop_name.to_lower(), 1.5)

func handle_shop_click(pos: Vector2) -> void:
	var crop_names = CROP_DATA.keys()
	for i in range(crop_names.size()):
		var buy_rect = Rect2(480, 330 + i * 58, 320, 44)
		if buy_rect.has_point(pos):
			buy_seed(crop_names[i])
			return
	var close_rect = Rect2(490, 520, 300, 42)
	if close_rect.has_point(pos):
		shop_open = false

func spend_stamina(amount: int) -> bool:
	if stamina < amount:
		set_message("Not enough stamina. Sleep to recover.", 1.8)
		return false
	stamina -= amount
	return true

func spawn_forage() -> void:
	forage_spots.clear()
	var spawn_rects = [
		Rect2(25 * TILE, 18 * TILE, 18 * TILE, 11 * TILE),
		Rect2(18 * TILE, 4 * TILE, 9 * TILE, 7 * TILE),
		Rect2(2 * TILE, 24 * TILE, 5 * TILE, 6 * TILE),
	]
	var forage_names = FORAGE_DATA.keys()
	for i in range(5):
		var rect: Rect2 = spawn_rects.pick_random()
		var pos = Vector2(randf_range(rect.position.x, rect.end.x), randf_range(rect.position.y, rect.end.y))
		if not player_collides(pos):
			forage_spots.append({"pos": pos, "type": forage_names.pick_random()})

func nearby_forage_index() -> int:
	for i in range(forage_spots.size()):
		if player_pos.distance_to(forage_spots[i].pos) < 42.0:
			return i
	return -1

func collect_forage(index: int) -> void:
	var item = forage_spots[index].type
	var pos = forage_spots[index].pos
	forage_inventory[item] += 1
	forage_spots.remove_at(index)
	add_action_pop(pos, "+%s" % item)
	set_message("Picked %s." % item.to_lower(), 1.4)

func mara_dialog() -> String:
	if not mara_quest_done and crops["Parsnip"] > 0:
		crops["Parsnip"] -= 1
		money += 120
		friendship += 1
		mara_quest_done = true
		add_action_pop(npc_pos(), "+120g")
		return "Mara: That parsnip is exactly what I needed. Take 120g. Come by again when the farm is thriving."
	if not mara_quest_done:
		return "Mara: Bring me one parsnip when you harvest your first batch. I will pay better than the bin."
	if friendship == 1:
		return "Mara: Good work. Try turnips next. They take longer, but the profit feels much nicer."
	return "Mara: The valley rewards routine. Water, sleep, sell, then expand."

func facing_tile() -> Vector2i:
	var tile = player_tile()
	return tile + Vector2i(int(facing.x), int(facing.y))

func player_tile() -> Vector2i:
	var foot_point = player_pos + Vector2(0, TILE * 0.45)
	return Vector2i(floor(foot_point.x / TILE), floor(foot_point.y / TILE))

func hovered_tile() -> Vector2i:
	var world_mouse = get_world_mouse()
	return Vector2i(floor(world_mouse.x / TILE), floor(world_mouse.y / TILE))

func get_world_mouse() -> Vector2:
	var viewport = get_viewport()
	if viewport == null:
		return tile_center(facing_tile())
	return viewport.get_mouse_position() + camera

func tile_is_reachable(tile: Vector2i) -> bool:
	return player_pos.distance_to(tile_center(tile)) <= 92.0

func face_tile(tile: Vector2i) -> void:
	var diff = tile_center(tile) - player_pos
	if abs(diff.x) > abs(diff.y):
		facing = Vector2(sign(diff.x), 0)
	else:
		facing = Vector2(0, sign(diff.y))

func tile_center(tile: Vector2i) -> Vector2:
	return Vector2(tile.x * TILE + TILE / 2.0, tile.y * TILE + TILE / 2.0)

func add_action_pop(pos: Vector2, text: String) -> void:
	action_pops.append({"pos": pos, "text": text, "life": 1.0, "max_life": 1.0})

func tile_key(tile: Vector2i) -> String:
	return "%d,%d" % [tile.x, tile.y]

func is_farm_tile(tile: Vector2i) -> bool:
	return tile.x >= 5 and tile.x <= 22 and tile.y >= 15 and tile.y <= 29

func is_near_rect(rect: Rect2) -> bool:
	return rect.grow(34.0).has_point(player_pos)

func house_rect() -> Rect2:
	return Rect2(6 * TILE, 4 * TILE, 7 * TILE, 5 * TILE)

func shop_rect() -> Rect2:
	return Rect2(30 * TILE, 6 * TILE, 9 * TILE, 6 * TILE)

func home_sleep_rect() -> Rect2:
	var home = house_rect()
	return Rect2(home.position + Vector2(home.size.x / 2.0 - 28.0, home.size.y - 12.0), Vector2(56.0, 48.0))

func shipping_bin_rect() -> Rect2:
	return Rect2(8 * TILE, 12 * TILE, 4 * TILE, 2 * TILE)

func npc_pos() -> Vector2:
	return Vector2(35 * TILE, 15 * TILE)

func set_message(text: String, duration: float = 2.5) -> void:
	message = text
	message_timer = duration

func _draw() -> void:
	draw_set_transform(-camera, 0.0, Vector2.ONE)
	draw_world()
	draw_interaction_prompts()
	draw_action_pops()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_time_tint()
	draw_hud()
	if shop_open:
		draw_shop()
	if dialog_open:
		draw_dialog()
	if message_timer > 0.0:
		draw_message()

func draw_world() -> void:
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("#6c9655"))
	for y in range(MAP_H):
		for x in range(MAP_W):
			var tile = Vector2i(x, y)
			var rect = Rect2(x * TILE, y * TILE, TILE, TILE)
			var color = Color("#83aa63")
			if y < 4:
				color = Color("#5f8fb4")
			elif is_farm_tile(tile):
				color = Color("#9a7448")
			elif x > 27 and y > 4 and y < 18:
				color = Color("#7fa56a")
			if (x + y) % 2 == 0:
				color = color.lightened(0.035)
			draw_rect(rect, color, true)
			if y >= 4 and not is_farm_tile(tile) and ((x * 13 + y * 7) % 11 == 0):
				var sway = sin(anim_time * 1.6 + x * 0.7 + y) * 2.0
				draw_line(rect.position + Vector2(9, 24), rect.position + Vector2(11 + sway, 14), Color(0.15, 0.42, 0.18, 0.32), 1.5)
				draw_line(rect.position + Vector2(18, 25), rect.position + Vector2(16 - sway, 16), Color(0.12, 0.36, 0.16, 0.28), 1.5)
			if y < 4 and x % 4 == 0:
				var wave_y = rect.position.y + 14 + sin(anim_time * 1.8 + x) * 3.0
				draw_line(Vector2(rect.position.x + 4, wave_y), Vector2(rect.position.x + 26, wave_y + 2), Color(0.82, 0.95, 1.0, 0.22), 1.2)
	draw_paths()
	draw_field_edges()
	draw_world_details()
	draw_farm_plots()
	draw_buildings()
	draw_forage()
	draw_npc()
	draw_player()

func draw_paths() -> void:
	for x in range(13, 31):
		draw_rect(Rect2(x * TILE, 10 * TILE, TILE, TILE), Color("#d1b47b"), true)
	for y in range(9, 20):
		draw_rect(Rect2(14 * TILE, y * TILE, TILE, TILE), Color("#d1b47b"), true)
	draw_rect(Rect2(28 * TILE, 10 * TILE, 4 * TILE, TILE), Color("#d1b47b"), true)
	for x in range(13, 31, 3):
		draw_circle(Vector2(x * TILE + 12, 10 * TILE + 21), 2.0, Color(0.38, 0.28, 0.15, 0.16))
	for y in range(9, 20, 2):
		draw_circle(Vector2(14 * TILE + 22, y * TILE + 10), 2.0, Color(0.38, 0.28, 0.15, 0.16))

func draw_field_edges() -> void:
	var field = Rect2(5 * TILE, 15 * TILE, 18 * TILE, 15 * TILE)
	draw_rect(field, Color(0.26, 0.16, 0.08, 0.18), false, 3.0)
	for x in range(5, 24):
		if x % 2 == 0:
			draw_line(Vector2(x * TILE, 15 * TILE), Vector2(x * TILE + 12, 15 * TILE - 6), Color(0.34, 0.22, 0.12, 0.45), 2.0)
			draw_line(Vector2(x * TILE, 30 * TILE), Vector2(x * TILE + 12, 30 * TILE + 6), Color(0.34, 0.22, 0.12, 0.45), 2.0)
	for y in range(15, 31):
		if y % 2 == 1:
			draw_line(Vector2(5 * TILE, y * TILE), Vector2(5 * TILE - 6, y * TILE + 12), Color(0.34, 0.22, 0.12, 0.45), 2.0)
			draw_line(Vector2(23 * TILE, y * TILE), Vector2(23 * TILE + 6, y * TILE + 12), Color(0.34, 0.22, 0.12, 0.45), 2.0)

func draw_world_details() -> void:
	for y in range(5, MAP_H):
		for x in range(MAP_W):
			var tile = Vector2i(x, y)
			if is_farm_tile(tile):
				continue
			var seed = x * 41 + y * 67
			var base = Vector2(x * TILE, y * TILE)
			if seed % 37 == 0:
				draw_circle(base + Vector2(11, 22), 2.4, Color("#e8d9a2"))
				draw_circle(base + Vector2(15, 20), 2.0, Color("#f1c6d2"))
				draw_line(base + Vector2(13, 23), base + Vector2(13, 28), Color(0.16, 0.38, 0.16, 0.45), 1.0)
			elif seed % 43 == 0:
				draw_ellipse(base + Vector2(18, 23), 5.0, 3.0, Color(0.25, 0.25, 0.22, 0.26))
			elif seed % 31 == 0:
				draw_line(base + Vector2(7, 28), base + Vector2(11, 18), Color(0.1, 0.3, 0.12, 0.24), 1.1)
				draw_line(base + Vector2(18, 29), base + Vector2(17, 19), Color(0.1, 0.3, 0.12, 0.22), 1.1)

func draw_farm_plots() -> void:
	for key in plots.keys():
		var parts = key.split(",")
		var tile = Vector2i(int(parts[0]), int(parts[1]))
		var plot = plots[key]
		var rect = Rect2(tile.x * TILE + 2, tile.y * TILE + 2, TILE - 4, TILE - 4)
		if plot.tilled:
			draw_rect(rect, Color("#65482f"), true)
			draw_rect(rect, Color(0.92, 0.74, 0.48, 0.10), false, 1.0)
			draw_line(rect.position + Vector2(5, 8), rect.position + Vector2(rect.size.x - 4, 6), Color(0.21, 0.13, 0.08, 0.35), 1.3)
			draw_line(rect.position + Vector2(4, 19), rect.position + Vector2(rect.size.x - 6, 22), Color(0.21, 0.13, 0.08, 0.3), 1.3)
		if plot.watered:
			draw_rect(rect.grow(-3), Color(0.42, 0.66, 0.8, 0.42), true)
			draw_circle(rect.position + Vector2(9, 9), 2.0, Color(0.85, 0.95, 1.0, 0.45))
		if plot.crop != "":
			var age = int(plot.age)
			var data = CROP_DATA[plot.crop]
			var center = rect.get_center()
			var crop_sway = sin(anim_time * 2.2 + tile.x * 0.8 + tile.y) * 1.8
			var stem = 5 + age * 3
			draw_line(center + Vector2(0, 8), center + Vector2(crop_sway, -stem), Color("#2f7136"), 3.0)
			draw_circle(center + Vector2(-5 + crop_sway, -stem + 3), 4 + age, Color("#5fbf56"))
			draw_circle(center + Vector2(5 + crop_sway, -stem + 3), 4 + age, Color("#6bd064"))
			if plot.crop == "Bean":
				draw_line(center + Vector2(-7 + crop_sway, 6), center + Vector2(7 + crop_sway, -stem + 1), Color("#3c8f47"), 2.0)
			elif plot.crop == "Turnip":
				draw_circle(center + Vector2(crop_sway, 8), min(5 + age, 9), Color(0.66, 0.42, 0.72, 0.26))
			if age >= int(data.grow_days):
				draw_circle(center + Vector2(crop_sway, -stem - 2), 6, data.color)
				draw_circle(center + Vector2(crop_sway - 2, -stem - 4), 2, data.color.lightened(0.2))

func draw_buildings() -> void:
	draw_house(house_rect(), "HOME")
	draw_house(shop_rect(), "SEEDS")
	var sleep = home_sleep_rect()
	var pulse = 0.5 + sin(anim_time * 3.0) * 0.5
	draw_rect(sleep, Color(0.42, 0.66, 0.95, 0.16 + pulse * 0.12), true)
	draw_rect(sleep, Color("#dfefff"), false, 2)
	draw_string(ThemeDB.fallback_font, sleep.position + Vector2(9, 31), "SLEEP", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#fff8dc"))
	var bin = shipping_bin_rect()
	draw_rect(bin, Color("#5a3d2d"), true)
	draw_rect(Rect2(bin.position + Vector2(8, -8), Vector2(bin.size.x - 16, 14)), Color("#37261d"), true)
	draw_rect(bin, Color("#f5e6b2"), false, 2)
	draw_circle(bin.position + Vector2(bin.size.x - 17, 16), 4, Color("#f5e6b2"))
	draw_string(ThemeDB.fallback_font, bin.position + Vector2(16, 42), "BIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f8efd5"))
	draw_rect(Rect2(38 * TILE, 16 * TILE, 3 * TILE, 3 * TILE), Color("#6a7b4e"), true)

func draw_house(rect: Rect2, label: String) -> void:
	draw_rect(Rect2(rect.position + Vector2(8, rect.size.y - 2), Vector2(rect.size.x - 16, 12)), Color(0, 0, 0, 0.12), true)
	draw_rect(rect, Color("#b96d4d"), true)
	draw_rect(rect.grow(-6), Color(1, 1, 1, 0.05), false, 2)
	for i in range(4):
		draw_line(rect.position + Vector2(14 + i * 48, 16), rect.position + Vector2(14 + i * 48, rect.size.y - 8), Color(0.47, 0.22, 0.16, 0.18), 1.0)
	var roof = PackedVector2Array([
		rect.position + Vector2(-8, 12),
		rect.position + Vector2(rect.size.x / 2.0, -34),
		rect.position + Vector2(rect.size.x + 8, 12),
	])
	draw_colored_polygon(roof, Color("#7e3f34"))
	draw_polyline(roof + PackedVector2Array([roof[0]]), Color("#542a25"), 3.0)
	draw_rect(Rect2(rect.position + Vector2(24, 46), Vector2(28, 24)), Color("#f0c77d"), true)
	draw_rect(Rect2(rect.position + Vector2(rect.size.x - 52, 46), Vector2(28, 24)), Color("#f0c77d"), true)
	draw_rect(Rect2(rect.position + Vector2(28, 50), Vector2(20, 16)), Color("#6fa7bd"), true)
	draw_rect(Rect2(rect.position + Vector2(rect.size.x - 48, 50), Vector2(20, 16)), Color("#6fa7bd"), true)
	draw_rect(Rect2(rect.position + Vector2(rect.size.x / 2.0 - 18, rect.size.y - 34), Vector2(36, 34)), Color("#493328"), true)
	draw_rect(Rect2(rect.position + Vector2(rect.size.x / 2.0 - 11, rect.size.y - 21), Vector2(22, 8)), Color("#e9c56f"), true)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(18, rect.size.y - 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#fff0d0"))

func draw_forage() -> void:
	for spot in forage_spots:
		var pos: Vector2 = spot.pos
		var item = spot.type
		var color: Color = FORAGE_DATA[item].color
		draw_ellipse(pos + Vector2(0, 7), 11.0, 5.0, Color(0, 0, 0, 0.13))
		if item == "Berry":
			draw_circle(pos + Vector2(-4, 2), 5, color)
			draw_circle(pos + Vector2(2, 0), 5, color.darkened(0.08))
			draw_circle(pos + Vector2(5, 4), 4, color.lightened(0.08))
			draw_line(pos + Vector2(1, 0), pos + Vector2(7, -6), Color("#2f7136"), 2.0)
		else:
			draw_rect(Rect2(pos + Vector2(-7, 3), Vector2(14, 7)), Color("#e5d8c4"), true)
			draw_ellipse(pos + Vector2(0, 0), 12.0, 7.0, color)
			draw_ellipse(pos + Vector2(3, -1), 5.0, 3.0, color.lightened(0.14))

func draw_npc() -> void:
	var pos = npc_pos()
	var bob = sin(anim_time * 2.0) * 1.5
	pos.y += bob
	draw_circle(pos + Vector2(0, 17), 12, Color(0, 0, 0, 0.14))
	draw_rect(Rect2(pos + Vector2(-15, 0), Vector2(30, 26)), Color("#3d6f7b"), true)
	draw_circle(pos + Vector2(0, -12), 12, Color("#d7a678"))
	draw_rect(Rect2(pos + Vector2(-11, -22), Vector2(22, 8)), Color("#5a3f75"), true)
	draw_circle(pos + Vector2(-4, -13), 1.6, Color("#1b1714"))
	draw_circle(pos + Vector2(4, -13), 1.6, Color("#1b1714"))

func draw_player() -> void:
	var bob = sin(walk_phase) * 2.0 if player_moving else sin(anim_time * 1.6) * 0.6
	var pos = player_pos + Vector2(0, bob)
	draw_circle(pos + Vector2(0, 16), 12, Color(0, 0, 0, 0.16))
	draw_rect(Rect2(pos + Vector2(-12, -2), Vector2(24, 29)), Color("#365f8b"), true)
	draw_rect(Rect2(pos + Vector2(-9, 2), Vector2(18, 9)), Color("#4f7dab"), true)
	draw_circle(pos + Vector2(0, -13), 13, Color("#d5a06f"))
	draw_rect(Rect2(pos + Vector2(-9, -24), Vector2(18, 7)), Color("#4d3328"), true)
	var arm_swing = sin(walk_phase) * 5.0 if player_moving else 0.0
	draw_line(pos + Vector2(-9, 5), pos + Vector2(-18, 17 + arm_swing), Color("#d5a06f"), 4)
	draw_line(pos + Vector2(9, 5), pos + Vector2(18, 17 - arm_swing), Color("#d5a06f"), 4)
	draw_circle(pos + Vector2(-4, -14), 1.6, Color("#1b1714"))
	draw_circle(pos + Vector2(4, -14), 1.6, Color("#1b1714"))
	draw_tool_target_highlights()

func draw_tool_target_highlights() -> void:
	var facing_target = facing_tile()
	var facing_rect = Rect2(facing_target.x * TILE + 5, facing_target.y * TILE + 5, TILE - 10, TILE - 10)
	draw_rect(facing_rect, Color(1, 1, 1, 0.08), true)
	draw_rect(facing_rect, Color(1, 0.96, 0.78, 0.45), false, 1.5)
	var mouse_target = hovered_tile()
	if mouse_target == facing_target:
		return
	var center = tile_center(mouse_target)
	var mouse_rect = Rect2(mouse_target.x * TILE + 3, mouse_target.y * TILE + 3, TILE - 6, TILE - 6)
	var reachable = tile_is_reachable(mouse_target)
	var farm = is_farm_tile(mouse_target)
	var fill = Color(0.65, 1.0, 0.55, 0.18) if reachable and farm else Color(1.0, 0.35, 0.25, 0.12)
	var line = Color("#b7ff8a") if reachable and farm else Color(1.0, 0.4, 0.32, 0.55)
	draw_line(player_pos + Vector2(0, -4), center, Color(line.r, line.g, line.b, 0.32), 1.2)
	draw_rect(mouse_rect, fill, true)
	draw_rect(mouse_rect, line, false, 2.0)
	if reachable and farm:
		draw_string(ThemeDB.fallback_font, center + Vector2(-34, -22), tools[selected_slot], HORIZONTAL_ALIGNMENT_CENTER, 68, 12, Color("#fff8dc"))

func draw_interaction_prompts() -> void:
	var prompt = current_prompt()
	if prompt.text == "":
		return
	var pos: Vector2 = prompt.pos + Vector2(0, -42 + sin(anim_time * 4.0) * 3.0)
	var rect = Rect2(pos - Vector2(58, 24), Vector2(116, 30))
	draw_rect(rect, Color(0.08, 0.06, 0.04, 0.72), true)
	draw_rect(rect, Color("#fff2c5"), false, 1.5)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(12, 20), "E  %s" % prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#fff8dc"))

func current_prompt() -> Dictionary:
	if is_near_rect(home_sleep_rect()):
		return {"text": "Sleep", "pos": home_sleep_rect().get_center()}
	if is_near_rect(shop_rect()):
		return {"text": "Shop", "pos": shop_rect().get_center()}
	if is_near_rect(shipping_bin_rect()):
		return {"text": "Ship", "pos": shipping_bin_rect().get_center()}
	var forage_index = nearby_forage_index()
	if forage_index >= 0:
		return {"text": "Pick", "pos": forage_spots[forage_index].pos}
	if player_pos.distance_to(npc_pos()) < 70.0:
		return {"text": "Talk", "pos": npc_pos()}
	return {"text": "", "pos": Vector2.ZERO}

func draw_action_pops() -> void:
	for pop in action_pops:
		var alpha = clamp(pop.life / pop.max_life, 0.0, 1.0)
		var pos: Vector2 = pop.pos
		draw_string(ThemeDB.fallback_font, pos + Vector2(-32, -28), pop.text, HORIZONTAL_ALIGNMENT_CENTER, 64, 15, Color(1.0, 0.96, 0.78, alpha))

func draw_panel(rect: Rect2, fill: Color, border: Color) -> void:
	draw_rect(Rect2(rect.position + Vector2(3, 4), rect.size), Color(0, 0, 0, 0.22), true)
	draw_rect(rect, fill, true)
	draw_rect(rect.grow(-4), Color(1, 1, 1, 0.035), false, 1)
	draw_rect(rect, border, false, 2)

func draw_coin(pos: Vector2) -> void:
	draw_circle(pos, 8, Color("#e6b84f"))
	draw_circle(pos + Vector2(-2, -2), 3, Color("#ffe28a"))
	draw_circle(pos, 8, Color("#815d20"), false, 1.3)

func draw_tool_icon(center: Vector2, tool: String, selected: bool) -> void:
	var dark = Color("#211811") if selected else Color("#f8efd5")
	if tool == "Hoe":
		draw_line(center + Vector2(-12, 12), center + Vector2(10, -12), dark, 3.0)
		draw_line(center + Vector2(4, -12), center + Vector2(18, -8), dark, 4.0)
	elif tool == "Water":
		draw_rect(Rect2(center + Vector2(-11, -7), Vector2(18, 18)), dark, false, 3.0)
		draw_line(center + Vector2(7, -2), center + Vector2(18, -10), dark, 3.0)
		draw_circle(center + Vector2(18, -10), 3, dark)
	else:
		var color = CROP_DATA[tool].color if CROP_DATA.has(tool) else Color("#fff1ce")
		draw_circle(center, 9, color)
		draw_line(center + Vector2(0, 7), center + Vector2(0, 15), Color("#4f8b3d"), 2.0)
		draw_circle(center + Vector2(-5, 11), 4, Color("#79d184"))

func draw_time_tint() -> void:
	var day_progress = clamp(float(minutes - DAY_START) / float(DAY_END - DAY_START), 0.0, 1.0)
	var evening = smoothstep(0.68, 1.0, day_progress)
	var morning = 1.0 - smoothstep(0.0, 0.18, day_progress)
	if evening > 0.0:
		draw_rect(Rect2(Vector2.ZERO, SCREEN_SIZE), Color(0.18, 0.08, 0.22, evening * 0.28), true)
	if morning > 0.0:
		draw_rect(Rect2(Vector2.ZERO, SCREEN_SIZE), Color(1.0, 0.7, 0.32, morning * 0.10), true)

func draw_hud() -> void:
	draw_panel(Rect2(18, 16, 300, 94), Color("#2b2118"), Color("#f0d59c"))
	draw_string(ThemeDB.fallback_font, Vector2(38, 48), "Day %d" % day, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#fff1ce"))
	draw_string(ThemeDB.fallback_font, Vector2(132, 48), format_time(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#f6dfaa"))
	draw_coin(Vector2(44, 78))
	draw_string(ThemeDB.fallback_font, Vector2(62, 84), "%dg" % money, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#fff1ce"))
	draw_string(ThemeDB.fallback_font, Vector2(178, 84), "Mara %d" % friendship, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ffd6e3"))

	draw_panel(Rect2(336, 16, 248, 62), Color("#233224"), Color("#b9e8a8"))
	draw_string(ThemeDB.fallback_font, Vector2(354, 42), "Energy", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#eff7df"))
	draw_rect(Rect2(424, 31, 132, 16), Color(0.09, 0.13, 0.08, 0.72), true)
	draw_rect(Rect2(426, 33, 128 * float(stamina) / float(max_stamina), 12), Color("#79d184"), true)
	draw_string(ThemeDB.fallback_font, Vector2(424, 65), "%d / %d" % [stamina, max_stamina], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#eff7df"))

	draw_panel(Rect2(SCREEN_SIZE.x - 286, 16, 268, 116), Color("#241e18"), Color("#e6c891"))
	draw_string(ThemeDB.fallback_font, Vector2(SCREEN_SIZE.x - 266, 44), "Inventory", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#fff1ce"))
	draw_string(ThemeDB.fallback_font, Vector2(SCREEN_SIZE.x - 266, 70), "Seeds  P%d  T%d  B%d" % [seeds["Parsnip"], seeds["Turnip"], seeds["Bean"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f6dfaa"))
	draw_string(ThemeDB.fallback_font, Vector2(SCREEN_SIZE.x - 266, 94), "Crops  P%d  T%d  B%d" % [crops["Parsnip"], crops["Turnip"], crops["Bean"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f6dfaa"))
	draw_string(ThemeDB.fallback_font, Vector2(SCREEN_SIZE.x - 266, 118), "Forage %d" % [forage_inventory["Berry"] + forage_inventory["Mushroom"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f6dfaa"))

	draw_panel(Rect2(18, SCREEN_SIZE.y - 112, 550, 96), Color("#241d16"), Color("#f0d59c"))
	for i in range(tools.size()):
		var rect = Rect2(34 + i * 104, SCREEN_SIZE.y - 92, 88, 62)
		var selected = i == selected_slot
		draw_rect(rect, Color("#f3d083") if selected else Color("#5a4631"), true)
		draw_rect(rect, Color("#fff2c5") if selected else Color(1, 0.92, 0.72, 0.4), false, 2)
		draw_tool_icon(rect.position + Vector2(44, 24), tools[i], selected)
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(8, 53), "%d %s" % [i + 1, tools[i]], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 16, 12, Color("#1a1611") if selected else Color("#f8efd5"))

func draw_message() -> void:
	var rect = Rect2(330, 92, 620, 48)
	draw_panel(rect, Color("#2b2118"), Color("#e6c891"))
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(18, 31), message, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 36, 16, Color("#fff1ce"))

func draw_shop() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN_SIZE), Color(0, 0, 0, 0.45), true)
	var panel = Rect2(430, 210, 420, 390)
	draw_panel(panel, Color("#282018"), Color("#f5df9e"))
	draw_string(ThemeDB.fallback_font, Vector2(490, 280), "Seed Counter", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("#fff1ce"))
	var crop_names = CROP_DATA.keys()
	for i in range(crop_names.size()):
		var crop_name = crop_names[i]
		var data = CROP_DATA[crop_name]
		var row = Rect2(480, 330 + i * 58, 320, 44)
		draw_rect(row, Color("#6b8f50"), true)
		draw_rect(row.grow(-4), Color(1, 1, 1, 0.045), false, 1)
		draw_circle(row.position + Vector2(24, 22), 8, data.color)
		draw_string(ThemeDB.fallback_font, row.position + Vector2(48, 28), "%d  %s seed   %dg" % [i + 1, crop_name, data.seed_price], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#fff7d7"))
	draw_rect(Rect2(490, 520, 300, 42), Color("#4e3c2d"), true)
	draw_string(ThemeDB.fallback_font, Vector2(610, 548), "Close", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#fff7d7"))

func draw_dialog() -> void:
	var box = Rect2(178, 512, 924, 150)
	draw_panel(box, Color("#211a14"), Color("#f5df9e"))
	draw_circle(Vector2(226, 568), 24, Color("#d7a678"))
	draw_rect(Rect2(208, 590, 36, 22), Color("#3d6f7b"), true)
	draw_string(ThemeDB.fallback_font, Vector2(270, 560), dialog_text, HORIZONTAL_ALIGNMENT_LEFT, 780, 20, Color("#fff1ce"))
	draw_string(ThemeDB.fallback_font, Vector2(270, 632), "Press E to continue", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#d8c18c"))

func format_time() -> String:
	var hour = int(minutes / 60) % 24
	var minute = minutes % 60
	var suffix = "AM" if hour < 12 else "PM"
	var hour12 = hour % 12
	if hour12 == 0:
		hour12 = 12
	return "%d:%02d %s" % [hour12, minute, suffix]
