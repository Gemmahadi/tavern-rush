extends Node2D
## Tavern Rush — catch the ale, dodge the sour brew.
## A gnome bartender game for the Gnome Tavern Hackathon (Gno.land).
## All art is drawn in code; no external assets. Score is pushed to the
## web page via JavaScriptBridge so the page can show the on-chain
## submit command and the live Gno.land leaderboard.

enum State { MENU, PLAYING, GAMEOVER }

const W := 960.0
const H := 600.0
const PLAYER_Y := 512.0
const GAME_TIME := 60.0
const CATCH_HALF := 58.0
const SAVE_PATH := "user://tavern_rush.cfg"

var state: int = State.MENU
var player_x := W / 2.0
var player_target_x := W / 2.0
var score := 0
var best := 0
var lives := 3
var time_left := GAME_TIME
var combo := 0
var mult := 1
var spawn_timer := 0.0
var elapsed := 0.0
var items: Array = []
var particles: Array = []
var floaters: Array = []
var rng := RandomNumberGenerator.new()
var mouse_control := false

# UI
var ui: CanvasLayer
var score_label: Label
var time_label: Label
var lives_label: Label
var combo_label: Label
var title_label: Label
var subtitle_label: Label
var hint_label: Label
var start_button: Button
var again_button: Button
var copy_button: Button
var result_label: Label

func _ready() -> void:
	rng.randomize()
	_load_best()
	_build_ui()
	_show_menu()
	queue_redraw()

func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best = int(cfg.get_value("scores", "best", 0))

func _save_best() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("scores", "best", best)
	cfg.save(SAVE_PATH)

# ---------------------------------------------------------------- UI

func _make_label(text: String, size: int, pos: Vector2, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.position = pos
	ui.add_child(l)
	return l

func _make_button(text: String, pos: Vector2, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.add_theme_font_size_override("font_size", 22)
	ui.add_child(b)
	return b

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	score_label = _make_label("Score: 0", 26, Vector2(16, 10), Color(1, 0.9, 0.5))
	time_label = _make_label("60", 30, Vector2(W / 2 - 40, 8), Color(1, 1, 1))
	lives_label = _make_label("♥♥♥", 26, Vector2(W - 130, 10), Color(1, 0.45, 0.45))
	combo_label = _make_label("", 20, Vector2(16, 44), Color(1, 0.8, 0.2))
	title_label = _make_label("TAVERN RUSH", 64, Vector2(W / 2 - 250, 120), Color(1, 0.85, 0.3))
	subtitle_label = _make_label("Pip the gnome is pouring — catch the ale, dodge the sour brew!", 22, Vector2(W / 2 - 330, 205), Color(1, 1, 1))
	hint_label = _make_label("Left / Right or A / D, mouse, touch to move\nAle +10  •  Golden stein +50  •  Sour brew -1 life\n60 seconds - chain catches for a combo multiplier up to x3!", 20, Vector2(W / 2 - 230, 250), Color(0.95, 0.9, 0.75))
	result_label = _make_label("", 26, Vector2(W / 2 - 200, 300), Color(1, 0.9, 0.5))
	start_button = _make_button("START POURING", Vector2(W / 2 - 140, 400), Vector2(280, 56))
	start_button.pressed.connect(_start_game)
	again_button = _make_button("PLAY AGAIN", Vector2(W / 2 - 140, 400), Vector2(280, 56))
	again_button.pressed.connect(_start_game)
	copy_button = _make_button("COPY ON-CHAIN SUBMIT COMMAND", Vector2(W / 2 - 200, 470), Vector2(400, 48))
	copy_button.pressed.connect(_copy_submit_command)

func _show_menu() -> void:
	state = State.MENU
	title_label.visible = true
	title_label.text = "TAVERN RUSH"
	subtitle_label.visible = true
	subtitle_label.text = "Pip the gnome is pouring — catch the ale, dodge the sour brew!"
	hint_label.visible = true
	result_label.visible = false
	start_button.visible = true
	again_button.visible = false
	copy_button.visible = false
	_update_hud()

func _show_gameover() -> void:
	state = State.GAMEOVER
	var is_new_best := score > best and score > 0
	if score > best:
		best = score
		_save_best()
	title_label.visible = true
	title_label.text = "TIME'S UP!"
	subtitle_label.visible = true
	subtitle_label.text = "The tavern cheers for Pip!"
	result_label.visible = true
	if is_new_best:
		result_label.text = "Your score: %d      Best: %d      (new best!)" % [score, best]
	else:
		result_label.text = "Your score: %d      Best: %d" % [score, best]
	hint_label.visible = true
	hint_label.text = "Submit this score to the on-chain leaderboard!"
	hint_label.position = Vector2(W / 2 - 230, 250)
	result_label.position = Vector2(W / 2 - 200, 330)
	start_button.visible = false
	again_button.visible = true
	copy_button.visible = true
	_update_hud()
	_push_score_to_page()

func _update_hud() -> void:
	score_label.text = "Score: %d" % score
	time_label.text = "%d" % int(ceil(max(time_left, 0.0)))
	lives_label.text = "Lives: %d" % max(lives, 0)
	combo_label.text = "COMBO x%d  (%d in a row)" % [mult, combo] if combo >= 2 else ""

# ---------------------------------------------------------------- game flow

func _start_game() -> void:
	score = 0
	lives = 3
	time_left = GAME_TIME
	combo = 0
	mult = 1
	elapsed = 0.0
	spawn_timer = 0.5
	items.clear()
	particles.clear()
	floaters.clear()
	player_x = W / 2.0
	player_target_x = W / 2.0
	state = State.PLAYING
	title_label.visible = false
	subtitle_label.visible = false
	hint_label.visible = false
	result_label.visible = false
	start_button.visible = false
	again_button.visible = false
	copy_button.visible = false
	_update_hud()
	_push_score_to_page()

func _game_over() -> void:
	_show_gameover()

func _push_score_to_page() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if(window.tavernScore){window.tavernScore(%d,%d);}" % [score, best])

func _copy_submit_command() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if(window.tavernCopyCommand){window.tavernCopyCommand(%d);}" % score)

# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if state != State.PLAYING and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER):
			_start_game()
	if event is InputEventMouseMotion and state == State.PLAYING:
		mouse_control = true
		player_target_x = clamp(event.position.x, 50.0, W - 50.0)
	if event is InputEventMouseButton and event.pressed and state == State.PLAYING:
		mouse_control = true
		player_target_x = clamp(event.position.x, 50.0, W - 50.0)
	if event is InputEventScreenDrag and state == State.PLAYING:
		player_target_x = clamp(event.position.x, 50.0, W - 50.0)
	if event is InputEventScreenTouch and event.pressed and state == State.PLAYING:
		player_target_x = clamp(event.position.x, 50.0, W - 50.0)

func _process(delta: float) -> void:
	if state == State.PLAYING:
		var dir := 0.0
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			dir -= 1.0
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			dir += 1.0
		if dir != 0.0:
			mouse_control = false
			player_target_x = clamp(player_target_x + dir * 520.0 * delta, 50.0, W - 50.0)
		player_x = move_toward(player_x, player_target_x, 900.0 * delta)
		elapsed += delta
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			_update_hud()
			_game_over()
			queue_redraw()
			return
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			_spawn_item()
			var base: float = 0.85 - min(elapsed * 0.008, 0.45)
			spawn_timer = base * rng.randf_range(0.7, 1.3)
		_update_items(delta)
		_update_hud()
	_update_particles(delta)
	_update_floaters(delta)
	queue_redraw()

# ---------------------------------------------------------------- items

func _spawn_item() -> void:
	var roll := rng.randf()
	var kind := "ale"
	if roll < 0.10:
		kind = "stein"
	elif roll < 0.32:
		kind = "sour"
	var speed: float = 190.0 + min(elapsed * 3.0, 220.0) + rng.randf_range(-20.0, 40.0)
	items.append({
		"x": rng.randf_range(50.0, W - 50.0),
		"y": -30.0,
		"vy": speed,
		"kind": kind,
		"wob": rng.randf_range(0.0, TAU),
	})

func _update_items(delta: float) -> void:
	var i := items.size() - 1
	while i >= 0:
		var it: Dictionary = items[i]
		it["y"] = float(it["y"]) + float(it["vy"]) * delta
		it["wob"] = float(it["wob"]) + delta * 3.0
		var x: float = float(it["x"]) + sin(float(it["wob"])) * 12.0 * delta
		it["x"] = x
		var y: float = it["y"]
		if y >= PLAYER_Y - 55.0 and y <= PLAYER_Y + 25.0 and abs(x - player_x) < CATCH_HALF:
			_catch_item(it)
			items.remove_at(i)
		elif y > H + 20.0:
			if String(it["kind"]) == "ale" or String(it["kind"]) == "stein":
				combo = 0
				mult = 1
			items.remove_at(i)
		i -= 1

func _catch_item(it: Dictionary) -> void:
	var kind := String(it["kind"])
	var x: float = it["x"]
	var y: float = it["y"]
	if kind == "sour":
		lives -= 1
		combo = 0
		mult = 1
		_add_floater(x, y, "SOUR! -1 life", Color(0.5, 1, 0.4))
		_burst(x, y, Color(0.4, 0.9, 0.3), 14)
		if lives <= 0:
			_game_over()
			return
	else:
		var pts := 10 if kind == "ale" else 50
		combo += 1
		mult = mini(1 + combo / 4, 3)
		var gained := pts * mult
		score += gained
		_add_floater(x, y, "+%d" % gained, Color(1, 0.85, 0.3) if kind == "ale" else Color(1, 0.75, 0.1))
		_burst(x, y, Color(1, 0.8, 0.25), 12 if kind == "ale" else 22)

func _burst(x: float, y: float, color: Color, n: int) -> void:
	for k in n:
		var a := rng.randf_range(0.0, TAU)
		var sp := rng.randf_range(40.0, 190.0)
		particles.append({"x": x, "y": y, "vx": cos(a) * sp, "vy": sin(a) * sp - 60.0, "life": 0.6, "color": color, "size": rng.randf_range(3.0, 7.0)})

func _add_floater(x: float, y: float, text: String, color: Color) -> void:
	floaters.append({"x": x, "y": y, "text": text, "life": 1.0, "color": color})

func _update_particles(delta: float) -> void:
	var i := particles.size() - 1
	while i >= 0:
		var p: Dictionary = particles[i]
		p["x"] = float(p["x"]) + float(p["vx"]) * delta
		p["y"] = float(p["y"]) + float(p["vy"]) * delta
		p["vy"] = float(p["vy"]) + 320.0 * delta
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			particles.remove_at(i)
		i -= 1

func _update_floaters(delta: float) -> void:
	var i := floaters.size() - 1
	while i >= 0:
		var f: Dictionary = floaters[i]
		f["y"] = float(f["y"]) - 55.0 * delta
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			floaters.remove_at(i)
		i -= 1

# ---------------------------------------------------------------- drawing

func _draw() -> void:
	_draw_tavern()
	_draw_items()
	_draw_player()
	_draw_particles()
	_draw_floaters()

func _draw_tavern() -> void:
	# warm wooden wall
	draw_rect(Rect2(0, 0, W, H), Color(0.23, 0.14, 0.08))
	for k in 6:
		var y := 40.0 + k * 78.0
		draw_line(Vector2(0, y), Vector2(W, y), Color(0.16, 0.09, 0.05), 3.0)
	# shelf with bottles
	draw_rect(Rect2(60, 96, 840, 14), Color(0.35, 0.2, 0.1))
	for k in 9:
		var bx := 90.0 + k * 92.0
		var bc: Color = [Color(0.2, 0.5, 0.25), Color(0.55, 0.3, 0.12), Color(0.7, 0.55, 0.15)][k % 3]
		draw_rect(Rect2(bx, 58, 22, 38), bc)
		draw_rect(Rect2(bx + 7, 46, 8, 14), Color(0.15, 0.1, 0.06))
	# hanging lamps
	for lx in [180.0, 480.0, 780.0]:
		draw_line(Vector2(lx, 0), Vector2(lx, 52), Color(0.1, 0.08, 0.05), 3.0)
		draw_circle(Vector2(lx, 66), 26.0, Color(1, 0.8, 0.35, 0.18))
		draw_circle(Vector2(lx, 66), 13.0, Color(1, 0.85, 0.4))
	# window with moon
	draw_rect(Rect2(W - 170, 150, 110, 130), Color(0.12, 0.16, 0.3))
	draw_rect(Rect2(W - 170, 150, 110, 130), Color(0.05, 0.05, 0.1), false, 4.0)
	draw_line(Vector2(W - 115, 150), Vector2(W - 115, 280), Color(0.05, 0.05, 0.1), 4.0)
	draw_line(Vector2(W - 170, 215), Vector2(W - 60, 215), Color(0.05, 0.05, 0.1), 4.0)
	draw_circle(Vector2(W - 100, 190), 18.0, Color(0.95, 0.93, 0.75))
	# bar counter at the bottom
	draw_rect(Rect2(0, 556, W, 44), Color(0.32, 0.19, 0.09))
	draw_rect(Rect2(0, 556, W, 8), Color(0.45, 0.28, 0.13))
	# floor line glow where the gnome stands
	draw_rect(Rect2(0, 548, W, 3), Color(1, 0.8, 0.3, 0.25))

func _draw_mug(x: float, y: float, body: Color, foam: Color, gold: bool) -> void:
	draw_rect(Rect2(x - 16, y - 18, 32, 36), body)
	draw_rect(Rect2(x - 16, y - 18, 32, 6), foam)
	draw_circle(Vector2(x - 8, y - 18), 6.0, foam)
	draw_circle(Vector2(x + 2, y - 20), 7.0, foam)
	draw_circle(Vector2(x + 11, y - 18), 5.0, foam)
	draw_arc(Vector2(x + 20, y), 10.0, -PI / 2.0, PI / 2.0, 12, body.lightened(0.15), 5.0)
	draw_rect(Rect2(x - 12, y - 8, 5, 22), Color(1, 1, 1, 0.25))
	if gold:
		draw_circle(Vector2(x, y + 2), 7.0, Color(1, 0.9, 0.2))
		draw_circle(Vector2(x, y + 2), 3.5, Color(0.7, 0.5, 0.05))

func _draw_items() -> void:
	for it in items:
		var x: float = it["x"]
		var y: float = it["y"]
		match String(it["kind"]):
			"ale":
				_draw_mug(x, y, Color(0.85, 0.55, 0.12), Color(0.98, 0.95, 0.85), false)
			"sour":
				_draw_mug(x, y, Color(0.25, 0.6, 0.2), Color(0.6, 0.95, 0.45), false)
				draw_circle(Vector2(x - 5, y - 2), 3.0, Color(0.1, 0.2, 0.05))
				draw_circle(Vector2(x + 6, y - 2), 3.0, Color(0.1, 0.2, 0.05))
			"stein":
				_draw_mug(x, y, Color(0.95, 0.75, 0.15), Color(1, 0.95, 0.7), true)
				draw_rect(Rect2(x - 18, y - 26, 36, 7), Color(0.75, 0.6, 0.1))

func _draw_player() -> void:
	var x := player_x
	var y := PLAYER_Y
	# shadow
	_draw_shadow_ellipse(Vector2(x, y + 46), 42.0, 8.0, Color(0, 0, 0, 0.35))
	# tunic
	draw_colored_polygon(PackedVector2Array([
		Vector2(x - 26, y + 44), Vector2(x + 26, y + 44),
		Vector2(x + 18, y + 2), Vector2(x - 18, y + 2)]), Color(0.16, 0.45, 0.2))
	# belt + buckle
	draw_rect(Rect2(x - 24, y + 22, 48, 8), Color(0.35, 0.2, 0.08))
	draw_rect(Rect2(x - 6, y + 21, 12, 10), Color(0.95, 0.8, 0.2))
	# arms + tray
	draw_line(Vector2(x - 18, y + 8), Vector2(x - 34, y - 12), Color(0.16, 0.45, 0.2), 8.0)
	draw_line(Vector2(x + 18, y + 8), Vector2(x + 34, y - 12), Color(0.16, 0.45, 0.2), 8.0)
	draw_rect(Rect2(x - 40, y - 20, 80, 6), Color(0.55, 0.38, 0.18))
	draw_rect(Rect2(x - 12, y - 38, 24, 18), Color(0.85, 0.55, 0.12))
	draw_circle(Vector2(x - 5, y - 38), 4.0, Color(0.98, 0.95, 0.85))
	draw_circle(Vector2(x + 5, y - 39), 5.0, Color(0.98, 0.95, 0.85))
	# beard
	draw_colored_polygon(PackedVector2Array([
		Vector2(x - 20, y - 18), Vector2(x + 20, y - 18),
		Vector2(x + 8, y + 16), Vector2(x, y + 24), Vector2(x - 8, y + 16)]), Color(0.95, 0.95, 0.95))
	# face
	draw_circle(Vector2(x, y - 22), 19.0, Color(0.95, 0.78, 0.6))
	# nose
	draw_circle(Vector2(x, y - 16), 5.0, Color(0.9, 0.65, 0.5))
	# eyes
	draw_circle(Vector2(x - 8, y - 28), 2.5, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(x + 8, y - 28), 2.5, Color(0.1, 0.1, 0.1))
	# red pointy hat
	draw_colored_polygon(PackedVector2Array([
		Vector2(x - 22, y - 36), Vector2(x + 22, y - 36), Vector2(x + 6, y - 72)]), Color(0.75, 0.16, 0.12))
	draw_circle(Vector2(x + 6, y - 72), 5.0, Color(0.98, 0.95, 0.85))
	draw_rect(Rect2(x - 23, y - 40, 46, 7), Color(0.6, 0.1, 0.1))

func _draw_shadow_ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 24.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func _draw_particles() -> void:
	for p in particles:
		var c: Color = p["color"]
		c.a = clamp(float(p["life"]) / 0.6, 0.0, 1.0)
		draw_circle(Vector2(float(p["x"]), float(p["y"])), float(p["size"]), c)

func _draw_floaters() -> void:
	var font := ThemeDB.fallback_font
	for f in floaters:
		var c: Color = f["color"]
		c.a = clamp(float(f["life"]), 0.0, 1.0)
		draw_string(font, Vector2(float(f["x"]) - 20, float(f["y"])), String(f["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, c)
