class_name Main
extends Node
## The game around the match: menu, settings, pause and results.

const SKILLS := ["Squire", "Knight", "Oathbreaker"]
const GRAPHICS := ["Low", "Medium", "High", "Ultra"]
const LINEUP := Kits.ORDER
const FLOURISH := {"oathwarden": ["threshold", 0.22], "ruinscribe": ["binding_glyph", 0.24], "thornwright": ["hunters_roll", 0.05], "lanternkeeper": ["lantern_light", 0.24], "ashrunner": ["knives_4", 0.13], "chainbound": ["break_the_seal", 0.28]}

var stage: Stage
var battle: Battle

var _ui: CanvasLayer
var _page: Control
var _menu_world: Node3D
var _cast := {}
var _hall: Node3D  ## The stage of the results screen.
var _hall_cast: Array[Figure] = []
var _pick := ""
var _sounds: Sounds
var _music: Music
var _cam: Camera3D
var _drift := 0.0
var _slow_t := 0.0
var _slow_n := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = true
	Settings.load_file()
	Keys.apply()
	Keys.pad_menus()
	stage = Stage.new()
	stage.process_mode = PROCESS_MODE_PAUSABLE
	add_child(stage)
	_sounds = Sounds.new()
	add_child(_sounds)
	_music = Music.new()
	add_child(_music)
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	apply_settings()
	open_menu()


func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(Settings.music, 0.0001) * 1.4))
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if Settings.fullscreen else DisplayServer.WINDOW_MODE_MAXIMIZED
		if DisplayServer.window_get_mode() != want and not OS.has_feature("editor"):
			DisplayServer.window_set_mode(want)
	stage.apply_quality()


func _input(e: InputEvent) -> void:
	if Keys.touched(e):
		if battle == null and _page and _page.has_node("Card"):
			_card(_pick)
		if Keys.pad:
			_focus_first()


## A controller needs something selected on every page.
func _focus_first() -> void:
	if not Keys.pad or get_viewport().gui_get_focus_owner():
		return
	for b: Button in _page.find_children("*", "Button", true, false):
		if b.focus_mode == Control.FOCUS_ALL and b.is_visible_in_tree():
			b.grab_focus()
			return


func _unhandled_input(e: InputEvent) -> void:
	var stop: bool = e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE
	if e is InputEventJoypadButton and e.pressed and (e.button_index == JOY_BUTTON_START or (e.button_index == JOY_BUTTON_B and get_tree().paused)):
		stop = true
	if stop and battle and battle.world.winner < 0:
		if get_tree().paused:
			_resume()
		else:
			open_pause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and battle and battle.world.winner < 0 and not get_tree().paused and not battle.autoplay:
		open_pause()


# --- Pages ------------------------------------------------------------------

func _clear() -> void:
	get_viewport().gui_release_focus()
	_focus_first.call_deferred()
	if _page:
		_page.queue_free()
	_page = Control.new()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.theme = Look.theme()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_page)


func _button(text: String, act: Callable, wide := 380.0, tall := 64.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(wide, tall)
	b.pressed.connect(func() -> void:
		_sounds.ear("ui_click", -4.0)
		act.call())
	b.mouse_entered.connect(func() -> void: _sounds.ear("ui_hover", -14.0))
	return b


func _column(gap := 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v


func _label(text: String, size: int, c := Look.IVORY, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("outline_size", 6)
	if font:
		l.add_theme_font_override("font", font)
	return l


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var s := Look._flat(Color(0.045, 0.058, 0.066, 0.88), Color(Look.GOLD, 0.55))
	s.set_content_margin_all(30)
	p.add_theme_stylebox_override("panel", s)
	return p


# --- Menu -------------------------------------------------------------------

func open_menu() -> void:
	_close_hall()
	stage.set_hour(0)
	get_tree().paused = false
	if battle:
		battle.queue_free()
		battle = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_sounds.loop("amb_wind", -20.0)
	_music.play("menu")
	if _menu_world == null:
		_menu_world = Node3D.new()
		add_child(_menu_world)
		for key in LINEUP:
			var f := Figure.make(key, 0)
			f.rotation.y = PI
			_menu_world.add_child(f)
			_cast[key] = f
			if key == "oathwarden":
				f.rest("Idle_Loop")
		_cam = Camera3D.new()
		_cam.fov = 38
		_cam.far = 420
		_menu_world.add_child(_cam)
	_cam.make_current()
	_menu_page()
	_pick = ""
	choose(Settings.champion, false)


## Soft dark edges, so words read over a bright scene.
func _scrim(left: bool, wide: float, a := 0.72) -> void:
	var g := Gradient.new()
	g.colors = [Color(0.02, 0.03, 0.04, a), Color(0.02, 0.03, 0.04, 0.0)]
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 4
	var r := TextureRect.new()
	r.texture = t
	r.flip_h = not left
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE if left else Control.PRESET_RIGHT_WIDE)
	r.offset_left = 0.0 if left else -wide
	r.offset_right = wide if left else 0.0


func _menu_page() -> void:
	_clear()
	_scrim(true, 900)
	_scrim(false, 1050, 0.85)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo_word.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.position = Vector2(70, 60)
	logo.size = Vector2(560, 60)
	_page.add_child(logo)
	var left := _column()
	left.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	left.position += Vector2(70, -70)
	var play := _button("Play", start_match, 420, 96)
	play.add_theme_font_override("font", Look.title)
	play.add_theme_font_size_override("font_size", 52)
	left.add_child(play)
	left.add_child(_button("Practice", practice, 420))
	left.add_child(_button("Watch a match", watch_match, 420))
	var skill := _button("", Callable(), 420)
	var name_skill := func() -> void: skill.text = "Bots: %s" % SKILLS[Settings.skill]
	name_skill.call()
	skill.pressed.connect(func() -> void:
		Settings.skill = (Settings.skill + 1) % 3
		Settings.save_file()
		name_skill.call())
	left.add_child(skill)
	left.add_child(_button("Settings", func() -> void: open_settings(_menu_page_again), 420))
	left.add_child(_button("Quit", func() -> void: get_tree().quit(), 420))
	_page.add_child(left)
	play.grab_focus.call_deferred()


func _menu_page_again() -> void:
	_menu_page()
	var key := _pick
	_pick = ""
	choose(key, false)


func choose(key: String, loud := true) -> void:
	if key == _pick:
		return
	_pick = key
	Settings.champion = key
	Settings.save_file()
	var at := LINEUP.find(key)
	for i in LINEUP.size():
		var f: Figure = _cast[LINEUP[i]]
		var slot := posmod(i - at, LINEUP.size())
		var spot: Vector3 = [Vector3(0.0, 0, 35.2), Vector3(1.2, 0, 31.4), Vector3(2.0, 0, 28.6), Vector3(-5.0, 0, 28.0), Vector3(-3.5, 0, 30.2), Vector3(-1.9, 0, 32.4)][slot]
		if loud:
			f.create_tween().tween_property(f, "position", spot, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			f.position = spot
	if loud:
		var fl: Array = FLOURISH[key]
		(_cast[key] as Figure).act(fl[0], fl[1], fl[1])
		_sounds.ear({"oathwarden": "threshold", "ruinscribe": "clause", "thornwright": "thornwright_loose_", "lanternkeeper": "lantern_light", "ashrunner": "ashrunner_cross", "chainbound": "break_the_seal"}[key], -10.0)
	_card(key)


func _card(key: String) -> void:
	var old := _page.get_node_or_null("Card")
	if old:
		old.name = "Gone"
		old.queue_free()
	var col := _column(12)
	col.name = "Card"
	col.custom_minimum_size.x = 600
	col.add_child(_kit(key))
	var picks := HBoxContainer.new()
	picks.add_theme_constant_override("separation", 12)
	for k in LINEUP:
		var b := _button("", choose.bind(k), 90, 90)
		b.tooltip_text = Kits.CHAMPIONS[k].title
		b.toggle_mode = true
		b.button_pressed = k == key
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.draw.connect(func() -> void:
			var on := b.button_pressed
			var near := b.is_hovered() or b.has_focus()
			Look.face(b, Rect2(Vector2(3, 3), b.size - Vector2(6, 6)), k, 0, Look.GOLD if on or near else Color(Look.GOLD, 0.35), Color.WHITE if on or near else Color(0.62, 0.62, 0.66), 10.0, 4.0 if on else 2.0))
		picks.add_child(b)
	col.add_child(picks)
	_page.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.offset_right = -70
	col.offset_left = -670


## Who a champion is and what every key does.
func _kit(key: String) -> PanelContainer:
	var d: Dictionary = Kits.CHAMPIONS[key]
	var box := _panel()
	var rows := _column(9)
	box.add_child(rows)
	var head := _column(2)
	head.add_child(_label(d.title, 58, Look.IVORY, Look.title))
	var been := Settings.record_line(key)
	head.add_child(_label("%s.  %s.%s" % [d.name, d.role, "" if been == "" else "  %s." % been], 28, Look.GOLD, Look.bold))
	var line := _label(d.line, 25, Look.IVORY)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 540
	head.add_child(line)
	rows.add_child(head)
	var always := _column(0)
	always.add_child(_label("Always   %s" % d.passive, 26, Look.GOLD, Look.bold))
	var why := _label(d.passive_text, 23, Look.IVORY.darkened(0.14))
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.custom_minimum_size.x = 540
	always.add_child(why)
	rows.add_child(always)
	for i in 5:
		var a := Kits.abilities(key)[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		var icon := TextureRect.new()
		icon.texture = Look.icon(a.id)
		icon.modulate = (Battle.HUE[key] as Color).lerp(Look.IVORY, 0.35)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(54, 54)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var words := _column(1)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_child(_label("%s   %s" % [Keys.label("slot%d" % i), a.title], 26, Look.IVORY, Look.bold))
		var t := _label(a.text, 23, Look.IVORY.darkened(0.14))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 466
		words.add_child(t)
		row.add_child(words)
		rows.add_child(row)
	return box


func _process(delta: float) -> void:
	if battle:
		_music.play(battle.mood())
	_watch_speed(delta)
	for f in _hall_cast:
		f.stride(Vector2.ZERO, delta)
	if _menu_world and _menu_world.visible:
		_drift += delta
		_cam.position = Vector3(sin(_drift * 0.16) * 0.22, 1.42 + sin(_drift * 0.11) * 0.05, 40.6)
		_cam.look_at(Vector3(0.15, 1.12, 35.0))
		for f: Figure in _cast.values():
			f.stride(Vector2.ZERO, delta)


## Steps the graphics down while a match runs under 50 frames a second.
func _watch_speed(delta: float) -> void:
	if battle == null or get_tree().paused or not Settings.auto or Settings.graphics == 0 or battle.autoplay:
		_slow_t = 0.0
		_slow_n = 0
		return
	_slow_t += delta
	_slow_n += 1
	if _slow_t > 6.0:
		if _slow_n / _slow_t < 50.0:
			Settings.graphics -= 1
			Settings.save_file()
			stage.apply_quality()
		_slow_t = 0.0
		_slow_n = 0


# --- Match ------------------------------------------------------------------

func start_match() -> void:
	begin_match(Settings.champion, Settings.skill, randi(), false)


## A quiet yard with three targets.
func practice() -> void:
	_leave_menu()
	stage.set_hour(Settings.hour - 1 if Settings.hour > 0 else 0)
	battle = Battle.practice(Settings.champion, randi())
	_open_battle()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Two teams of bots, with a camera that finds the fight.
func watch_match() -> void:
	begin_match(LINEUP.pick_random(), 2, randi(), true, 0.0, true)


func _leave_menu() -> void:
	_close_hall()
	get_tree().paused = false
	if battle:
		battle.free()
	if _menu_world:
		_menu_world.queue_free()
		_menu_world = null
		_cast.clear()
	_clear()
	_sounds.stop("amb_wind")


func _open_battle() -> void:
	battle.process_mode = PROCESS_MODE_PAUSABLE
	battle.finished.connect(open_results)
	add_child(battle)


func begin_match(key: String, skill: int, random_seed: int, auto: bool, warp := 0.0, watch := false) -> void:
	_leave_menu()
	stage.set_hour(Settings.hour - 1 if Settings.hour > 0 else random_seed % Stage.HOURS.size())
	var sides := Kits.sides(key, random_seed)
	battle = Battle.create(sides, random_seed, skill, auto)
	while battle.world.time < warp and battle.world.winner < 0:
		battle.world.step()
	if watch:
		battle.watcher = Watcher.new()
	if (watch or not auto) and warp == 0.0:
		battle.opening = Opening.new()
	_open_battle()
	if watch or not auto:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _shade(a := 0.6) -> void:
	var c := ColorRect.new()
	c.color = Color(0.02, 0.03, 0.035, a)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.add_child(c)


func _centre(node: Control) -> void:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(node)
	_page.add_child(c)


func open_pause() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	battle.hud.visible = false
	_clear()
	_shade()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	var v := _column()
	v.add_child(_label("Paused", 72, Look.IVORY, Look.title))
	v.add_child(_button("Resume", _resume))
	v.add_child(_button("Settings", func() -> void: open_settings(open_pause)))
	v.add_child(_button("Leave match", open_menu))
	v.add_child(_button("Quit game", func() -> void: get_tree().quit()))
	row.add_child(v)
	var box := _panel()
	var keys := _column(12)
	box.add_child(keys)
	for k: Array in [["Left stick" if Keys.pad else "  ".join([Keys.label("ahead"), Keys.label("left"), Keys.label("back"), Keys.label("right")]), "Move"], [Keys.label("slot0"), "Basic attack"], ["  ".join([Keys.label("slot1"), Keys.label("slot2"), Keys.label("slot3"), Keys.label("slot4")]), "Abilities. Hold to aim, release to cast"], ["B" if Keys.pad else "RMB", "Cancel an aimed ability"], ["  ".join(Keys.PAD_VOW_NAMES) if Keys.pad else "1  2  3", "Swear a vow when offered"], [Keys.label("recall"), "Return home (5 seconds)"], [Keys.label("gather"), "Call allies to where you aim"], [Keys.label("fall_back"), "Call allies back"], [Keys.label("board"), "Scoreboard"], ["Menu" if Keys.pad else "Esc", "Pause"]]:
		var line := HBoxContainer.new()
		var a := _label(k[0], 26, Look.GOLD, Look.bold)
		a.custom_minimum_size.x = 190
		line.add_child(a)
		line.add_child(_label(k[1], 26))
		keys.add_child(line)
	for id: String in battle.me.vows:
		var vow: Dictionary = Kits.VOWS[id]
		keys.add_child(_label(vow.title, 34, Look.GOLD, Look.title))
		var terms := _label("%s %s" % [vow.gain, vow.price], 23)
		terms.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		terms.custom_minimum_size.x = 600
		keys.add_child(terms)
	row.add_child(box)
	row.add_child(_kit(battle.me.key))
	_centre(row)


func _resume() -> void:
	_clear()
	battle.hud.visible = true
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func open_settings(back: Callable) -> void:
	_clear()
	_shade(0.55)
	var box := _panel()
	var v := _column(16)
	v.custom_minimum_size.x = 780
	box.add_child(v)
	v.add_child(_label("Settings", 60, Look.IVORY, Look.title))
	var g := OptionButton.new()
	for n in GRAPHICS:
		g.add_item(n)
	g.select(Settings.graphics)
	g.item_selected.connect(func(i: int) -> void:
		Settings.graphics = i
		Settings.auto = false
		apply_settings())
	v.add_child(_row("Graphics", g))
	v.add_child(_row("Volume", _slider(0.0, 1.0, Settings.volume, func(x: float) -> void:
		Settings.volume = x
		apply_settings())))
	v.add_child(_row("Music", _slider(0.0, 1.0, Settings.music, func(x: float) -> void:
		Settings.music = x
		apply_settings())))
	v.add_child(_row("Look speed", _slider(0.2, 3.0, Settings.sensitivity, func(x: float) -> void: Settings.sensitivity = x)))
	v.add_child(_row("Field of view", _slider(54.0, 80.0, Settings.fov, func(x: float) -> void: Settings.fov = x)))
	v.add_child(_row("Match text size", _slider(0.85, 1.2, Settings.hud, func(x: float) -> void: Settings.hud = x)))
	v.add_child(_row("Screen shake", _slider(0.0, 1.0, Settings.shake, func(x: float) -> void: Settings.shake = x)))
	var h := OptionButton.new()
	h.add_item("Changes each match")
	for hour: Dictionary in Stage.HOURS:
		h.add_item(hour.name)
	h.select(Settings.hour)
	h.item_selected.connect(func(i: int) -> void: Settings.hour = i)
	v.add_child(_row("Time of day", h))
	var f := OptionButton.new()
	f.add_item("Fullscreen")
	f.add_item("Window")
	f.select(0 if Settings.fullscreen else 1)
	f.item_selected.connect(func(i: int) -> void:
		Settings.fullscreen = i == 0
		apply_settings())
	v.add_child(_row("Screen", f))
	var n := OptionButton.new()
	n.add_item("Hidden")
	n.add_item("Shown in the corner")
	n.select(1 if Settings.frames else 0)
	n.item_selected.connect(func(i: int) -> void: Settings.frames = i == 1)
	v.add_child(_row("Frame rate", n))
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 14)
	pair.add_child(_button("Change keys", func() -> void: open_keys(back)))
	pair.add_child(_button("Teach me the controls again", func() -> void: Settings.taught = false))
	v.add_child(pair)
	v.add_child(_button("Done", func() -> void:
		Settings.save_file()
		back.call()))
	_centre(box)


## Every action with its key. Press one, then press the key to use instead.
func open_keys(back: Callable) -> void:
	_clear()
	_shade(0.55)
	var box := _panel()
	var v := _column(18)
	box.add_child(v)
	v.add_child(_label("Keys", 60, Look.IVORY, Look.title))
	v.add_child(_label("Click an action, then press the new key or mouse button.", 28))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for action: String in Keys.NAMES:
		var b := KeyButton.new()
		b.action = action
		b.custom_minimum_size = Vector2(190, 56)
		b.changed.connect(func() -> void: open_keys(back))
		var r := _row(Keys.NAMES[action], b)
		grid.add_child(r)
	v.add_child(_button("Reset all keys", func() -> void:
		Keys.codes = Keys.DEFAULTS.duplicate()
		Keys.apply()
		open_keys(back)))
	v.add_child(_button("Done", func() -> void:
		Settings.save_file()
		open_settings(back)))
	_centre(box)


func _row(name: String, field: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	var l := _label(name, 28)
	l.custom_minimum_size.x = 260
	r.add_child(l)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(field)
	return r


func _slider(low: float, high: float, value: float, act: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.01
	s.value = value
	s.custom_minimum_size.y = 44
	s.value_changed.connect(act)
	return s


func open_results(won: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear()
	battle.hud.visible = false
	var w := battle.world
	var me := battle.me
	var watched := battle.watcher != null
	if not watched and not battle.autoplay:
		Settings.played(me.key, won)
	var tally := "" if watched else Settings.record_line(me.key)
	var winners := w.champions.filter(func(u: Unit) -> bool: return u.team == (w.winner if w.winner >= 0 else me.team))
	_curtain(winners, me)
	_scrim(true, 700, 0.5)
	_scrim(false, 700, 0.5)
	var stats := [false]
	var art := Control.new()
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func() -> void:
		var x := art.size.x / 2
		var mid := art.size.y / 2
		if stats[0]:
			art.draw_rect(Rect2(Vector2.ZERO, art.size), Color(0.02, 0.03, 0.04, 0.62))
			Report.draw(art, Vector2(x, mid + 14), w, me, watched)
		else:
			var dark := Color(0.02, 0.03, 0.04, 0.78)
			var low := art.size.y
			for band: Array in [[low - 460, low - 290, 0.0, 0.75], [low - 290, low, 0.75, 0.85]]:
				art.draw_polygon([Vector2(0, band[0]), Vector2(art.size.x, band[0]), Vector2(art.size.x, band[1]), Vector2(0, band[1])],
						[Color(dark, band[2]), Color(dark, band[2]), Color(dark, band[3]), Color(dark, band[3])])
			var deeds := _deeds(winners, w.champions)
			for i in winners.size():
				var u: Unit = _order_on_stage(winners, me)[i]
				var at := Vector2(x + (i - 1) * 400, art.size.y - 258)
				Look.text(art, Look.title, at, u.label, 50, Look.GOLD if u == me else Look.IVORY, 1)
				Look.text(art, Look.bold, at + Vector2(0, 48), deeds[u.id], 31, Look.side(u.team), 1)
		Look.text(art, Look.title, Vector2(x, 118 if stats[0] else 150), ("Oath wins" if w.winner == 0 else "Ruin wins") if watched else ("Victory" if won else "Defeat"), 88 if stats[0] else 120, Look.GOLD if won or watched else Look.RUIN, 1)
		Look.text(art, Look.body, Vector2(x, 160 if stats[0] else art.size.y - 156), ("Match length %d:%02d" % [int(w.time) / 60, int(w.time) % 60]) + ("" if tally == "" else "     %s: %s" % [me.label, tally]), 28, Look.IVORY, 1))
	_page.add_child(art)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.add_child(_button("Watch another", watch_match, 320) if watched else _button("Play again", start_match, 320))
	row.add_child(_button("Match story", func() -> void:
		stats[0] = not stats[0]
		(row.get_child(1) as Button).text = "The winners" if stats[0] else "Match story"
		art.queue_redraw(), 320))
	row.add_child(_button("Main menu", open_menu, 320))
	_page.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.offset_top = -120
	row.offset_bottom = -56


## The player stands in the middle when they won, else whoever struck most.
func _order_on_stage(winners: Array, me: Unit) -> Array:
	var out := winners.duplicate()
	out.sort_custom(func(a: Unit, b: Unit) -> bool: return a.dealt > b.dealt)
	var star: Unit = me if me in winners else out[0]
	out.erase(star)
	out.insert(1, star)
	return out


## What each of them did best, never the same thing twice.
func _deeds(winners: Array, everyone: Array[Unit]) -> Dictionary:
	var ways := {
		"%d kills": func(u: Unit) -> float: return u.kills,
		"%.1fk damage": func(u: Unit) -> float: return u.dealt / 1000.0,
		"%.1fk healed": func(u: Unit) -> float: return u.healed / 1000.0,
		"%d assists": func(u: Unit) -> float: return u.assists,
	}
	var claims := []
	for way: String in ways:
		var top := 0.001
		for u in everyone:
			top = maxf(top, ways[way].call(u))
		for u: Unit in winners:
			claims.append([ways[way].call(u) / top, u.id, way, ways[way].call(u)])
	claims.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out := {}
	var used := []
	for c: Array in claims:
		if not out.has(c[1]) and c[2] not in used:
			used.append(c[2])
			out[c[1]] = (String(c[2]) % c[3]).replace("1 kills", "1 kill") if c[3] == 1.0 else String(c[2]) % c[3]
	return out


## The winning three take a bow in front of the gate.
func _curtain(winners: Array, me: Unit) -> void:
	battle.visible = false
	battle.process_mode = PROCESS_MODE_DISABLED
	RenderingServer.global_shader_parameter_set("hero", Vector4.ZERO)
	_hall = Node3D.new()
	add_child(_hall)
	var order := _order_on_stage(winners, me)
	for i in order.size():
		var u: Unit = order[i]
		var f := Figure.make(u.key, u.team)
		f.rotation.y = PI + (i - 1) * 0.22
		f.position = Vector3((i - 1) * 1.85, 0, 34.6 if i == 1 else 33.7)
		if u.key == "oathwarden":
			f.rest("Idle_Loop")
		_hall.add_child(f)
		_hall_cast.append(f)
		f.settle()
		var fl: Array = FLOURISH[u.key]
		f.create_tween().tween_callback(f.act.bind(fl[0], fl[1], fl[1])).set_delay(0.5 + [0.5, 0.0, 1.0][i])
	var cam := Camera3D.new()
	cam.fov = 38
	cam.far = 420
	_hall.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.5, 42.2), Vector3(0, 0.95, 34.0))
	cam.make_current()
	cam.create_tween().tween_property(cam, "position", Vector3(0, 1.42, 40.9), 6.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _close_hall() -> void:
	if _hall:
		_hall.queue_free()
		_hall = null
		_hall_cast.clear()
