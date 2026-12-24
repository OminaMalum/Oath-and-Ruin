class_name Field
## The shape of the arena: what can be walked on and what stops a shot.
## x is across the lane, y is along it (world z). Oath's base is at +y and
## Ruin's at -y; the two halves mirror each other. The art is built from the
## same numbers (view/stage.gd), so a wall you see is a wall you hit.

const LANE := 9.0
const TOWERS: Array[Vector2] = [Vector2(-5.6, 24.0), Vector2(5.6, 45.0)]
const CORE := Vector2(0, 66)
const SPAWN := Vector2(0, 73)
const COURT := Vector2(29.5, 0)
const FONT := Vector2(-27.5, 0)
## Where embers fall, one flank then the other.
const EMBERS: Array[Vector2] = [Vector2(19.5, 0), Vector2(-19.0, 0)]
const EXTENT := Vector2(46, 84)

## Walkable rectangles as centre x, centre y, half x, half y (mirrored in y).
const FLOORS: Array[Vector4] = [
	Vector4(0, 0, 9, 58), Vector4(0, 67, 17, 13),
	Vector4(-20, 0, 6.5, 44), Vector4(20, 0, 6.5, 44),
	Vector4(29.5, 0, 12.5, 13), Vector4(-25.5, 0, 9.5, 9.5),
	Vector4(-11, 11, 7, 3), Vector4(11, 11, 7, 3),
	Vector4(-11, 39, 7, 3), Vector4(11, 39, 7, 3),
]
## Round columns as x, y, radius (mirrored in y).
const COLUMNS: Array[Vector3] = [
	Vector3(6.4, 17.5, 0.8), Vector3(-6.4, 33.5, 0.8),
	Vector3(23.5, 7.5, 1.0), Vector3(35.5, 7.5, 1.0),
	Vector3(-19.5, 6.0, 0.8), Vector3(-10.5, 57.0, 1.2), Vector3(10.5, 57.0, 1.2),
]
## Broken walls standing free on the floor as x, y, half x, half y (mirrored).
const RUINS: Array[Vector4] = [
	Vector4(-20.5, 25, 2.4, 0.6), Vector4(19.5, 25, 2.4, 0.6),
]

const CELL := 0.5
static var _w := 0
static var _h := 0
static var _grid := PackedFloat32Array()
static var _nav: AStarGrid2D


static func _box(p: Vector2, b: Vector4) -> float:
	var d := Vector2(absf(p.x - b.x) - b.z, absf(p.y - b.y) - b.w)
	return Vector2(maxf(d.x, 0), maxf(d.y, 0)).length() + minf(maxf(d.x, d.y), 0)


## Distance to the edge of the floor, ignoring what stands on it.
static func _box_open(p: Vector2) -> float:
	p.y = absf(p.y)
	var open := -1e9
	for f in FLOORS:
		open = maxf(open, -_box(p, f))
	return open


## Distance to the nearest wall from exact shapes: above 0 is open floor.
static func exact(p: Vector2) -> float:
	p.y = absf(p.y)
	var open := _box_open(p)
	for c in COLUMNS:
		open = minf(open, p.distance_to(Vector2(c.x, c.y)) - c.z)
	for r in RUINS:
		open = minf(open, _box(p, r))
	return minf(open, p.distance_to(FONT) - 1.5)


static func setup() -> void:
	if _w > 0:
		return
	_w = int(EXTENT.x * 2 / CELL) + 1
	_h = int(EXTENT.y / CELL) + 2
	_grid.resize(_w * _h)
	for y in _h:
		for x in _w:
			_grid[y * _w + x] = exact(Vector2(x * CELL - EXTENT.x, y * CELL))
	_nav = AStarGrid2D.new()
	_nav.region = Rect2i(-int(EXTENT.x), -int(EXTENT.y), int(EXTENT.x) * 2, int(EXTENT.y) * 2)
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.update()
	for y in range(_nav.region.position.y, _nav.region.end.y):
		for x in range(_nav.region.position.x, _nav.region.end.x):
			var open := clearance(Vector2(x, y))
			if open < 0.7:
				_nav.set_point_solid(Vector2i(x, y))
			else:
				_nav.set_point_weight_scale(Vector2i(x, y), 1.0 + maxf(0.0, 1.8 - open))


## Same as exact(), from the grid (fast enough to call for everything, always).
static func clearance(p: Vector2) -> float:
	var gx := clampf((p.x + EXTENT.x) / CELL, 0, _w - 1.001)
	var gy := clampf(absf(p.y) / CELL, 0, _h - 1.001)
	var x := int(gx)
	var y := int(gy)
	var fx := gx - x
	var i := y * _w + x
	return lerpf(lerpf(_grid[i], _grid[i + 1], fx), lerpf(_grid[i + _w], _grid[i + _w + 1], fx), gy - y)


## Moves a circle out of the walls.
static func push_out(p: Vector2, radius: float) -> Vector2:
	for i in 3:
		var d := clearance(p)
		if d >= radius:
			break
		var g := Vector2(clearance(p + Vector2(0.2, 0)) - clearance(p - Vector2(0.2, 0)),
				clearance(p + Vector2(0, 0.2)) - clearance(p - Vector2(0, 0.2)))
		if g.length_squared() < 1e-8:
			g = Vector2(-p.x, 0.01)
		p += g.normalized() * (radius - d + 0.001)
	return p


## True when nothing blocks a circle of this size between two points.
static func clear_line(a: Vector2, b: Vector2, radius := 0.2) -> bool:
	var length := a.distance_to(b)
	var t := 0.0
	while t < length:
		var d := clearance(a.lerp(b, t / length)) - radius
		if d < 0.0:
			return false
		t += maxf(d, 0.25)
	return true


static func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	return _nav.get_point_path(_open_cell(a), _open_cell(b), true)


static func _open_cell(p: Vector2) -> Vector2i:
	var c := Vector2i(p.round()).clamp(_nav.region.position, _nav.region.end - Vector2i.ONE)
	if not _nav.is_point_solid(c):
		return c
	for r in range(1, 5):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var n := c + Vector2i(x, y)
				if _nav.region.has_point(n) and not _nav.is_point_solid(n):
					return n
	return c
