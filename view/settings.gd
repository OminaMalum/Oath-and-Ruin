class_name Settings
## Player choices, saved in user://settings.cfg.

const PATH := "user://settings.cfg"

static var graphics := 2
## Until the player picks a level, a slow machine steps itself down.
static var auto := true
## True once the first match has shown the controls.
static var taught := false
static var volume := 0.8
static var music := 0.7
static var sensitivity := 1.0
## How hard blows move the camera, from none to full.
static var shake := 1.0
## Field of view in degrees, top to bottom.
static var fov := 64.0
## How big everything on screen is during a match.
static var hud := 1.0
## 0 changes with every match, then day, dusk, night.
static var hour := 0
static var fullscreen := true
## Frames a second, in the corner of a match.
static var frames := false
static var skill := 1
static var champion := "oathwarden"
## Matches played and won with each champion.
static var record := {}


static func load_file() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	graphics = clampi(int(c.get_value("s", "graphics", graphics)), 0, 3)
	auto = bool(c.get_value("s", "auto", auto))
	taught = bool(c.get_value("s", "taught", taught))
	volume = clampf(float(c.get_value("s", "volume", volume)), 0.0, 1.0)
	music = clampf(float(c.get_value("s", "music", music)), 0.0, 1.0)
	sensitivity = clampf(float(c.get_value("s", "sensitivity", sensitivity)), 0.2, 3.0)
	shake = clampf(float(c.get_value("s", "shake", shake)), 0.0, 1.0)
	fov = clampf(float(c.get_value("s", "fov", fov)), 54.0, 80.0)
	hud = clampf(float(c.get_value("s", "hud", hud)), 0.85, 1.2)
	hour = clampi(int(c.get_value("s", "hour", hour)), 0, 3)
	frames = bool(c.get_value("s", "frames", frames))
	fullscreen = bool(c.get_value("s", "fullscreen", fullscreen))
	skill = clampi(int(c.get_value("s", "skill", skill)), 0, 2)
	champion = str(c.get_value("s", "champion", champion))
	for action: String in Keys.DEFAULTS:
		Keys.codes[action] = int(c.get_value("keys", action, Keys.DEFAULTS[action]))
	for k in Kits.ORDER:
		record[k] = Vector2i(c.get_value("record", k, Vector2i.ZERO))
	if champion not in Kits.ORDER:
		champion = Kits.ORDER[0]


static func save_file() -> void:
	var c := ConfigFile.new()
	for k: String in ["graphics", "auto", "taught", "volume", "music", "sensitivity", "shake", "fov", "hud", "hour", "fullscreen", "frames", "skill", "champion"]:
		c.set_value("s", k, {"graphics": graphics, "auto": auto, "taught": taught, "volume": volume, "music": music, "sensitivity": sensitivity, "shake": shake, "fov": fov, "hud": hud, "hour": hour, "fullscreen": fullscreen, "frames": frames, "skill": skill, "champion": champion}[k])
	for action: String in Keys.codes:
		c.set_value("keys", action, Keys.codes[action])
	for k: String in record:
		c.set_value("record", k, record[k])
	c.save(PATH)


static func played(key: String, won: bool) -> void:
	record[key] = Vector2i(record.get(key, Vector2i.ZERO)) + Vector2i(1, 1 if won else 0)
	save_file()


## "3 of 5 won", or nothing before the first.
static func record_line(key: String) -> String:
	var r := Vector2i(record.get(key, Vector2i.ZERO))
	if r.x == 0:
		return ""
	return "%d of %d won" % [r.y, r.x]
