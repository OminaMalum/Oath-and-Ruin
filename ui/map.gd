class_name MiniMap
extends Control
## The arena seen from above, turned so home is at the bottom and forward is up:
## left and right on the map are left and right on the screen.

const PX := 2.6

var battle: Battle
var _floor: ImageTexture


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Field.EXTENT * 2 * PX
	size = custom_minimum_size
	var w := int(size.x)
	var h := int(size.y)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var d := Field.clearance(_world(Vector2(x, y)))
			# Dark round the walls, clear beyond them, so the map hides little of the world.
			var c := Color(0.05, 0.065, 0.075, 0.72 * smoothstep(-4.5, -0.5, d))
			if d > 0.0:
				c = Color(0.40, 0.39, 0.36, 0.92)
			c = c.lerp(Color(0.80, 0.68, 0.45, 0.95), smoothstep(1.0, 0.2, absf(d)) * 0.75)
			img.set_pixel(x, y, c)
	_floor = ImageTexture.create_from_image(img)


func _flip() -> float:
	return World.side_of(0 if battle.watcher else battle.me.team)


func _world(p: Vector2) -> Vector2:
	var q := (p - size * 0.5) / PX * _flip()
	return q


func _px(p: Vector2) -> Vector2:
	return size * 0.5 + p * PX * _flip()


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_texture(_floor, Vector2.ZERO)
	var w := battle.world
	if w.time > w.font_at:
		draw_circle(_px(Field.FONT), 6, Color(0.4, 1.0, 0.8))
	if w.ember > 0:
		var p := _px(w.ember_spot)
		if w.ember == 1:
			draw_arc(p, 9, -PI / 2, -PI / 2 + TAU * (1.0 - (w.ember_at - w.time) / World.EMBER_WARN), 24, EmberView.HUE, 4.0, true)
		else:
			draw_circle(p, 11, Look.INK)
			draw_circle(p, 8.0 + sin(w.time * 5.0), EmberView.HUE)
	if w.colossus and w.colossus.alive:
		var p := _px(Field.COURT)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -10), p + Vector2(9, 0), p + Vector2(0, 10), p + Vector2(-9, 0)]), Look.WILD)
	for u in w.units:
		if not u.alive or u.is_champion():
			continue
		var p := _px(u.pos)
		var c := Look.side(u.team)
		match u.kind:
			Unit.Kind.MINION:
				draw_circle(p, 2.6, c)
			Unit.Kind.TOWER:
				draw_rect(Rect2(p - Vector2(7, 7), Vector2(14, 14)), Look.INK)
				draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), c)
			Unit.Kind.CORE:
				draw_circle(p, 12, Look.INK)
				draw_circle(p, 9.5, c)
			Unit.Kind.COLOSSUS:
				if u.team < 2:
					draw_circle(p, 8, Look.INK)
					draw_circle(p, 6, c)
	if not battle.pinged.is_empty():
		var age: float = w.time - battle.pinged.born
		if age < 4.0:
			var at := _px(battle.pinged.at)
			for i in 2:
				var k := fposmod(age * 1.2 + i * 0.5, 1.0)
				draw_arc(at, 6 + k * 22, 0, TAU, 28, Color(battle.pinged.hue, (1.0 - k) * minf(1.0, 4.0 - age)), 4.0, true)
			draw_circle(at, 5, battle.pinged.hue)
	for u in w.champions:
		if not u.alive:
			continue
		var p := _px(u.pos)
		if u == battle.me:
			var f := (_px(u.pos + u.facing()) - p).normalized()
			var s := f.orthogonal()
			draw_colored_polygon(PackedVector2Array([p + f * 15, p - f * 9 + s * 10, p - f * 4, p - f * 9 - s * 10]), Color.WHITE)
		else:
			draw_circle(p, 15.5, Look.INK)
			Look.face(self, Rect2(p - Vector2(13, 13), Vector2(26, 26)), u.key, u.team, Look.side(u.team), Color.WHITE, -1.0, 2.5)
