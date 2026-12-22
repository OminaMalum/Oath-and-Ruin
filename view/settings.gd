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
## 0 changes with every match, then day, dusk, night.
static var hour := 0
static var fullscreen := true
static var skill := 1
static var champion := "oathwarden"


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
	hour = clampi(int(c.get_value("s", "hour", hour)), 0, 3)
	fullscreen = bool(c.get_value("s", "fullscreen", fullscreen))
	skill = clampi(int(c.get_value("s", "skill", skill)), 0, 2)
	champion = str(c.get_value("s", "champion", champion))
	for action: String in Keys.DEFAULTS:
		Keys.codes[action] = int(c.get_value("keys", action, Keys.DEFAULTS[action]))
	if champion not in Kits.ORDER:
		champion = Kits.ORDER[0]


static func save_file() -> void:
	var c := ConfigFile.new()
	for k: String in ["graphics", "auto", "taught", "volume", "music", "sensitivity", "shake", "hour", "fullscreen", "skill", "champion"]:
		c.set_value("s", k, {"graphics": graphics, "auto": auto, "taught": taught, "volume": volume, "music": music, "sensitivity": sensitivity, "shake": shake, "hour": hour, "fullscreen": fullscreen, "skill": skill, "champion": champion}[k])
	for action: String in Keys.codes:
		c.set_value("keys", action, Keys.codes[action])
	c.save(PATH)
