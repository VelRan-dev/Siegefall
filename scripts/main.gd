extends Node2D

const SAVE_PATH := "user://siegefall_save.json"
const VIEW_SIZE := Vector2(1152, 648)
const UNIT_TYPES := [&"militia", &"archer", &"knight"]
const UNIT_DATA := {
	&"militia": {"name": "Bauernmiliz", "cost": 35.0, "damage": 9.0, "cooldown": 0.82, "color": Color("#d0a35a")},
	&"archer": {"name": "Bogenschütze", "cost": 125.0, "damage": 25.0, "cooldown": 1.48, "color": Color("#79a86f")},
	&"knight": {"name": "Ritter", "cost": 430.0, "damage": 68.0, "cooldown": 1.18, "color": Color("#8aa7c4")},
}

var gold := 75.0
var fortress_level := 1
var fortress_max_hp := 1200.0
var fortress_hp := 1200.0
var forge_level := 0
var units := {&"militia": 1, &"archer": 0, &"knight": 0}
var attack_timers := {&"militia": 0.0, &"archer": 0.0, &"knight": 0.0}
var elapsed := 0.0
var shake := 0.0
var toast := ""
var toast_timer := 0.0
var war_cry_end := 0.0
var war_cry_cooldown_end := 0.0
var save_timer := 0.0
var buttons: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var particles: Array[Dictionary] = []

func _ready() -> void:
	load_game()
	_build_buttons()
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	save_timer += delta
	shake = move_toward(shake, 0.0, delta * 18.0)
	toast_timer = maxf(0.0, toast_timer - delta)
	_update_combat(delta)
	_update_projectiles(delta)
	_update_particles(delta)
	if save_timer >= 15.0:
		save_timer = 0.0
		save_game()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
		get_tree().quit()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for button in buttons:
			if Rect2(button["rect"]).has_point(event.position):
				_activate_button(StringName(button["id"]))
				return

func _build_buttons() -> void:
	buttons.clear()
	for i in range(UNIT_TYPES.size()):
		buttons.append({"id": UNIT_TYPES[i], "rect": Rect2(842, 128 + i * 92, 272, 76)})
	buttons.append({"id": &"forge", "rect": Rect2(842, 416, 272, 72)})
	buttons.append({"id": &"war_cry", "rect": Rect2(842, 530, 272, 76)})

func _activate_button(id: StringName) -> void:
	if id in UNIT_TYPES:
		var cost := get_unit_cost(id)
		if gold < cost:
			_show_toast("Nicht genug Gold")
			return
		gold -= cost
		units[id] = int(units[id]) + 1
		return
	if id == &"forge":
		var cost := get_forge_cost()
		if gold < cost:
			_show_toast("Nicht genug Gold")
			return
		gold -= cost
		forge_level += 1
		return
	if id == &"war_cry":
		if elapsed < war_cry_cooldown_end:
			return
		war_cry_end = elapsed + 8.0
		war_cry_cooldown_end = elapsed + 30.0
		_show_toast("Kriegsschrei aktiviert!")

func _update_combat(delta: float) -> void:
	var speed_multiplier := 1.8 if is_war_cry_active() else 1.0
	for unit_type in UNIT_TYPES:
		var count := int(units[unit_type])
		if count <= 0:
			continue
		attack_timers[unit_type] = float(attack_timers[unit_type]) - delta * speed_multiplier
		if float(attack_timers[unit_type]) <= 0.0:
			attack_timers[unit_type] = float(UNIT_DATA[unit_type]["cooldown"])
			var damage := float(UNIT_DATA[unit_type]["damage"]) * count * get_damage_multiplier()
			if unit_type == &"archer":
				projectiles.append({"t": 0.0, "duration": 0.55, "damage": damage, "color": UNIT_DATA[unit_type]["color"]})
			else:
				_apply_damage(damage, UNIT_DATA[unit_type]["color"])

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		projectiles[i]["t"] = float(projectiles[i]["t"]) + delta
		if float(projectiles[i]["t"]) >= float(projectiles[i]["duration"]):
			_apply_damage(float(projectiles[i]["damage"]), Color(projectiles[i]["color"]))
			projectiles.remove_at(i)

func _update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		particles[i]["life"] = float(particles[i]["life"]) - delta
		particles[i]["velocity"] = Vector2(particles[i]["velocity"]) + Vector2(0, 310) * delta
		particles[i]["position"] = Vector2(particles[i]["position"]) + Vector2(particles[i]["velocity"]) * delta
		if float(particles[i]["life"]) <= 0.0:
			particles.remove_at(i)

func _apply_damage(amount: float, color: Color) -> void:
	fortress_hp -= amount
	gold += amount * 0.035
	shake = minf(12.0, shake + 2.5)
	for i in range(8):
		particles.append({
			"position": Vector2(890 + randf_range(-10, 35), 425 + randf_range(-85, 20)),
			"velocity": Vector2(randf_range(-110, 55), randf_range(-160, -45)),
			"life": randf_range(0.45, 0.85),
			"color": color.lerp(Color("#77736d"), 0.7),
		})
	if fortress_hp <= 0.0:
		var reward := round(55.0 * pow(float(fortress_level), 1.32))
		gold += reward
		fortress_level += 1
		fortress_max_hp = round(1200.0 * pow(1.52, fortress_level - 1))
		fortress_hp = fortress_max_hp
		_show_toast("Festung gefallen! +%s Gold" % format_number(reward))
		for i in range(28):
			particles.append({
				"position": Vector2(920 + randf_range(-110, 100), 380 + randf_range(-120, 80)),
				"velocity": Vector2(randf_range(-230, 180), randf_range(-260, -80)),
				"life": randf_range(0.8, 1.5),
				"color": Color("#b29162"),
			})

func get_unit_cost(unit_type: StringName) -> float:
	return ceil(float(UNIT_DATA[unit_type]["cost"]) * pow(1.17, int(units[unit_type])))

func get_forge_cost() -> float:
	return ceil(260.0 * pow(1.9, forge_level))

func get_damage_multiplier() -> float:
	var value := 1.0 + 0.20 * forge_level
	if is_war_cry_active():
		value *= 2.25
	return value

func is_war_cry_active() -> bool:
	return elapsed < war_cry_end

func estimate_dps() -> float:
	var dps := 0.0
	for unit_type in UNIT_TYPES:
		dps += int(units[unit_type]) * float(UNIT_DATA[unit_type]["damage"]) / float(UNIT_DATA[unit_type]["cooldown"])
	return dps * (1.0 + 0.20 * forge_level)

func _show_toast(message: String) -> void:
	toast = message
	toast_timer = 2.4

func save_game() -> void:
	var data := {
		"gold": gold,
		"fortress_level": fortress_level,
		"fortress_max_hp": fortress_max_hp,
		"fortress_hp": fortress_hp,
		"forge_level": forge_level,
		"militia": int(units[&"militia"]),
		"archer": int(units[&"archer"]),
		"knight": int(units[&"knight"]),
		"saved_at": int(Time.get_unix_time_from_system()),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed := JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	gold = maxf(0.0, float(parsed.get("gold", gold)))
	fortress_level = maxi(1, int(parsed.get("fortress_level", fortress_level)))
	fortress_max_hp = maxf(1.0, float(parsed.get("fortress_max_hp", fortress_max_hp)))
	fortress_hp = clampf(float(parsed.get("fortress_hp", fortress_hp)), 1.0, fortress_max_hp)
	forge_level = maxi(0, int(parsed.get("forge_level", forge_level)))
	units[&"militia"] = maxi(1, int(parsed.get("militia", 1)))
	units[&"archer"] = maxi(0, int(parsed.get("archer", 0)))
	units[&"knight"] = maxi(0, int(parsed.get("knight", 0)))
	var offline_seconds := clampi(int(Time.get_unix_time_from_system()) - int(parsed.get("saved_at", 0)), 0, 28800)
	if offline_seconds >= 30:
		var offline_damage := estimate_dps() * offline_seconds * 0.30
		fortress_hp = maxf(1.0, fortress_hp - fmod(offline_damage, fortress_max_hp))
		gold += offline_damage * 0.02

func _draw() -> void:
	_draw_world()
	_draw_army()
	_draw_fortress()
	_draw_projectiles()
	_draw_particles()
	_draw_ui()

func _draw_world() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color("#191d2a"))
	draw_rect(Rect2(0, 0, 1152, 235), Color("#252b3b"))
	draw_circle(Vector2(170, 105), 48, Color("#c9b782"))
	draw_circle(Vector2(188, 91), 49, Color("#252b3b"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,250),Vector2(120,180),Vector2(245,250),Vector2(390,170),Vector2(520,250),Vector2(700,185),Vector2(840,250)]), Color("#303747"))
	draw_rect(Rect2(0, 235, 824, 413), Color("#454334"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,500),Vector2(0,648),Vector2(824,648),Vector2(760,510),Vector2(420,455),Vector2(150,470)]), Color("#554a36"))
	_draw_tent(Vector2(58, 365), Color("#6f3d35"))
	_draw_tent(Vector2(158, 405), Color("#5f4933"))
	_draw_tent(Vector2(250, 350), Color("#6f3d35"))
	var flicker := sin(elapsed * 8.0) * 3.0
	draw_colored_polygon(PackedVector2Array([Vector2(205,434),Vector2(193,416),Vector2(206,389+flicker),Vector2(220,416),Vector2(214,434)]), Color("#d66a32"))
	draw_colored_polygon(PackedVector2Array([Vector2(204,432),Vector2(199,416),Vector2(207,401-flicker),Vector2(214,416),Vector2(211,432)]), Color("#f1bd55"))

func _draw_tent(origin: Vector2, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([origin+Vector2(0,46),origin+Vector2(34,0),origin+Vector2(69,46)]), color)
	draw_line(origin+Vector2(34,0), origin+Vector2(34,49), Color("#27231f"), 4)
	draw_rect(Rect2(origin+Vector2(27,27), Vector2(14,19)), Color("#25211e"))

func _draw_army() -> void:
	for type_index in range(UNIT_TYPES.size()):
		var unit_type := UNIT_TYPES[type_index]
		var count := mini(int(units[unit_type]), 10)
		for i in range(count):
			var row := i / 4
			var column := i % 4
			var base := Vector2(470 + column * 48 + type_index * 22, 400 + row * 54 + type_index * 32)
			_draw_unit(base, unit_type, i)

func _draw_unit(origin: Vector2, unit_type: StringName, index: int) -> void:
	var gait := sin(elapsed * 6.0 + index * 0.8)
	var bob := round(gait)
	var color: Color = UNIT_DATA[unit_type]["color"]
	draw_ellipse(origin+Vector2(0,2), Vector2(18,6), Color(0.03,0.03,0.03,0.45))
	draw_line(origin+Vector2(-6,-18+bob), origin+Vector2(-10+gait*4,0), Color("#3d332b"), 6)
	draw_line(origin+Vector2(6,-18+bob), origin+Vector2(10-gait*4,0), Color("#3d332b"), 6)
	if unit_type == &"archer":
		draw_rect(Rect2(origin+Vector2(-12,-49+bob), Vector2(24,31)), Color("#4f5a38"))
		draw_circle(origin+Vector2(0,-58+bob), 10, Color("#bd8f68"))
		draw_arc(origin+Vector2(18,-40+bob), 24, -1.2, 1.2, 10, Color("#a8753d"), 4)
		draw_line(origin+Vector2(18,-62+bob), origin+Vector2(18,-18+bob), Color("#d6cfb7"), 1)
	elif unit_type == &"knight":
		draw_rect(Rect2(origin+Vector2(-14,-51+bob), Vector2(28,34)), Color("#626d78"))
		draw_circle(origin+Vector2(0,-61+bob), 12, Color("#89939e"))
		draw_colored_polygon(PackedVector2Array([origin+Vector2(-23,-48+bob),origin+Vector2(-5,-53+bob),origin+Vector2(-4,-27+bob),origin+Vector2(-14,-17+bob),origin+Vector2(-25,-29+bob)]), Color("#556d87"))
		draw_line(origin+Vector2(12,-40+bob), origin+Vector2(38,-64+bob), Color("#d3d8d9"), 6)
	else:
		draw_rect(Rect2(origin+Vector2(-13,-48+bob), Vector2(26,31)), Color("#6c4a34"))
		draw_rect(Rect2(origin+Vector2(-15,-42+bob), Vector2(30,7)), color)
		draw_circle(origin+Vector2(0,-58+bob), 11, Color("#c79a70"))
		draw_line(origin+Vector2(10,-39+bob), origin+Vector2(38,-66+bob), Color("#604127"), 5)
		draw_rect(Rect2(origin+Vector2(32,-74+bob), Vector2(16,12)), Color("#a6aaab"))

func _draw_fortress() -> void:
	var ratio := clampf(fortress_hp / fortress_max_hp, 0.0, 1.0)
	var offset := Vector2(randf_range(-shake, shake), randf_range(-shake*0.4, shake*0.4))
	var origin := Vector2(725, 248) + offset
	var stone := Color("#77736d").lerp(Color("#554b45"), 1.0-ratio)
	draw_rect(Rect2(origin+Vector2(24,132), Vector2(230,136)), stone.darkened(0.22))
	draw_rect(Rect2(origin+Vector2(31,138), Vector2(216,130)), stone)
	draw_rect(Rect2(origin+Vector2(78,50), Vector2(130,218)), stone.darkened(0.12))
	_draw_tower(origin+Vector2(0,92), Vector2(62,176), stone)
	_draw_tower(origin+Vector2(196,86), Vector2(62,182), stone)
	_draw_tower(origin+Vector2(99,25), Vector2(82,243), stone)
	draw_rect(Rect2(origin+Vector2(116,203), Vector2(50,65)), Color("#2a2522"))
	draw_circle(origin+Vector2(141,204), 25, Color("#2a2522"))
	if ratio < 0.7:
		draw_polyline(PackedVector2Array([origin+Vector2(55,170),origin+Vector2(65,186),origin+Vector2(58,204),origin+Vector2(73,220)]), Color("#2c2928"), 4)
	if ratio < 0.35:
		draw_rect(Rect2(origin+Vector2(205,205), Vector2(25,25)), Color("#302b28"))

func _draw_tower(origin: Vector2, size: Vector2, stone: Color) -> void:
	draw_rect(Rect2(origin, size), stone.darkened(0.25))
	draw_rect(Rect2(origin+Vector2(6,6), size-Vector2(12,6)), stone)
	for i in range(3):
		draw_rect(Rect2(origin+Vector2(3+i*21,-14), Vector2(16,24)), stone.lightened(0.16))
	draw_rect(Rect2(origin+Vector2(size.x*0.5-6,42), Vector2(12,24)), Color("#29292d"))

func _draw_projectiles() -> void:
	for projectile in projectiles:
		var t := clampf(float(projectile["t"])/float(projectile["duration"]),0.0,1.0)
		var start := Vector2(650,365)
		var finish := Vector2(760,410)
		var pos := start.lerp(finish,t)+Vector2(0,-sin(t*PI)*85)
		var angle := (finish-start).angle()
		draw_set_transform(pos, angle)
		draw_line(Vector2(-12,0),Vector2(8,0),Color("#bb8a4d"),3)
		draw_set_transform(Vector2.ZERO,0)

func _draw_particles() -> void:
	for particle in particles:
		var color := Color(particle["color"])
		color.a = clampf(float(particle["life"]),0.0,1.0)
		draw_rect(Rect2(Vector2(particle["position"]),Vector2(5,5)),color)

func _draw_ui() -> void:
	draw_rect(Rect2(824,0,328,648), Color("#1c2029"))
	draw_line(Vector2(824,0),Vector2(824,648),Color("#9b7943"),3)
	draw_rect(Rect2(18,16,776,78),Color("#171b24"))
	draw_rect(Rect2(20,18,772,74),Color("#171b24"),false,2)
	var font := ThemeDB.fallback_font
	draw_string(font,Vector2(38,51),"◈  %s Gold"%format_number(gold),HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("#e2b75e"))
	draw_string(font,Vector2(245,45),"Festung %d"%fortress_level,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("#efe4ca"))
	var bar_rect := Rect2(245,58,355,18)
	draw_rect(bar_rect,Color("#292d35"))
	draw_rect(Rect2(bar_rect.position,Vector2(bar_rect.size.x*clampf(fortress_hp/fortress_max_hp,0,1),bar_rect.size.y)),Color("#8f3f37"))
	draw_string(font,Vector2(620,52),"DPS %s"%format_number(estimate_dps()),HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("#b8ad95"))
	draw_string(font,Vector2(874,58),"HEERLAGER",HORIZONTAL_ALIGNMENT_LEFT,-1,25,Color("#e2b75e"))
	draw_string(font,Vector2(854,86),"Verstärke den endlosen Sturm",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#b8ad95"))
	for i in range(buttons.size()):
		var button := buttons[i]
		var rect := Rect2(button["rect"])
		var hovered := rect.has_point(get_viewport().get_mouse_position())
		draw_rect(rect,Color("#333946") if hovered else Color("#262b35"))
		draw_rect(rect,Color("#d39c53") if hovered else Color("#4e5360"),false,2)
		var id := StringName(button["id"])
		if id in UNIT_TYPES:
			var data: Dictionary = UNIT_DATA[id]
			var text := "%s  ×%d"%[data["name"],int(units[id])]
			draw_string(font,rect.position+Vector2(14,28),text,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("#efe4ca"))
			draw_string(font,rect.position+Vector2(14,55),"%s Gold  •  %s Schaden"%[format_number(get_unit_cost(id)),format_number(float(data["damage"]))],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#b8ad95"))
		elif id==&"forge":
			draw_string(font,rect.position+Vector2(14,28),"⚒ Schmiede Stufe %d"%forge_level,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("#efe4ca"))
			draw_string(font,rect.position+Vector2(14,53),"+20% Schaden • %s Gold"%format_number(get_forge_cost()),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#b8ad95"))
		else:
			var label := "⚔ KRIEGSSCHREI"
			if is_war_cry_active():
				label = "⚔ KRIEGSSCHREI AKTIV"
			elif elapsed < war_cry_cooldown_end:
				label = "Kriegsschrei • %.0fs"%ceil(war_cry_cooldown_end-elapsed)
			draw_string(font,rect.position+Vector2(24,44),label,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("#fff0cb"))
	if toast_timer > 0.0:
		draw_string(font,Vector2(240,132),toast,HORIZONTAL_ALIGNMENT_CENTER,500,23,Color(1,0.88,0.54,minf(1.0,toast_timer)))

func draw_ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(17):
		var angle := TAU*float(i)/16.0
		points.append(center+Vector2(cos(angle)*radius.x,sin(angle)*radius.y))
	draw_colored_polygon(points,color)

func format_number(value: float) -> String:
	if value >= 1000000.0:
		return "%.2fM"%(value/1000000.0)
	if value >= 1000.0:
		return "%.1fk"%(value/1000.0)
	return str(int(round(value)))
