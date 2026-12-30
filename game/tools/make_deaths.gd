extends SceneTree
## Disegna le morti dei boss con boss_death_art.gd e le scrive in res://art: morte_NOME.png, con i fotogrammi
## ritagliati uno accanto all'altro, e morte_NOME.tres, che dice dove stanno.
## Uso: godot --headless --path game -s tools/make_deaths.gd, poi un import del progetto. Va rifatto se cambia il
## disegno di un boss.

const Art := preload("res://tools/boss_death_art.gd")
const WIDTH := 1024
## Quanto stanno lontani due ritagli.
const GAP := 1


func _initialize() -> void:
	var failed := 0
	for kind in BossDeath.DURATIONS:
		for i in BossDeath.names(kind).size():
			var made := build(kind, i)
			var path := BossDeath.PATH % BossDeath.names(kind)[i]
			var image: Image = made[0]
			if image.save_png(path + ".png") != OK or ResourceSaver.save(made[1], path + ".tres") != OK:
				push_error("morte non scritta: " + path)
				failed += 1
			print("%s: %s" % [path, image.get_size()])
	quit(1 if failed > 0 else 0)


## La morte di un boss con il faro da una delle sue parti: [Image, DeathFrames].
static func build(kind: StringName, side: int) -> Array:
	var art := Art.new()
	art.start(kind, Vector2.from_angle(deg_to_rad(BossDeath.TOWER_SIDES.get(kind, [0])[side])))
	var frames := DeathFrames.new()
	frames.count = BossDeath.frame_count(kind)
	var cuts: Array[Image] = []
	for layer in DeathFrames.Layer.size():
		for i in frames.count:
			art.progress = i / BossDeath.FPS / BossDeath.DURATIONS[kind]
			var drawing: Image = art.layers()[layer]
			var used := drawing.get_used_rect()
			frames.places.append(used.position - Art.SIZE / 2)
			cuts.append(drawing.get_region(used) if used.has_area() else null)
	return [_pack(cuts, frames), frames]


## Mette i ritagli in file, una sotto l'altra, dal più alto al più basso.
static func _pack(cuts: Array[Image], frames: DeathFrames) -> Image:
	frames.regions.resize(cuts.size())
	var order := range(cuts.size()).filter(func(i: int) -> bool: return cuts[i] != null)
	order.sort_custom(func(a: int, b: int) -> bool:
		return cuts[a].get_height() > cuts[b].get_height() or cuts[a].get_height() == cuts[b].get_height() and a < b)
	var at := Vector2i.ZERO
	var row := 0
	for i: int in order:
		var size := cuts[i].get_size()
		if at.x + size.x > WIDTH:
			at = Vector2i(0, at.y + row + GAP)
			row = 0
		frames.regions[i] = Rect2i(at, size)
		row = maxi(row, size.y)
		at.x += size.x + GAP
	var image := Image.create_empty(WIDTH, at.y + row, false, Image.FORMAT_RGBA8)
	for i: int in order:
		image.blit_rect(cuts[i], Rect2i(Vector2i.ZERO, cuts[i].get_size()), frames.regions[i].position)
	return image
