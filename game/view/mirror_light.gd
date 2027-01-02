class_name MirrorLight
extends RefCounted
## La luce del faro sul Banco che balla: dietro di lui fa ombra, e torna indietro a macchie che girano. Si vede e basta: chi è
## alla luce e chi no lo decide sempre Combat. I conti li fa mirror_map.gdshader in un'immagine a parte, grande quanto il campo in
## pixel del gioco: sul telefono per ognuno ce ne sono nove sullo schermo. Chi disegna la legge con mirror.gdshaderinc.

const KIND := &"banco"
const MAP: Shader = preload("res://view/mirror_map.gdshader")
const FISH: Texture2D = preload("res://art/ballo_banco_pesci.png")
## Quanto è grande la palla di ogni aspetto, in pixel.
const BALL_PX: Dictionary[StringName, float] = {&"banco": 30.0, &"banco_meta": 20.0, &"banco_quarto": 14.0}
## Quante se ne possono vedere insieme, come in mirror_map.gdshader.
const MOST := 8
## In quanti metri, entrando nella luce, comincia a riflettere, e in quanti secondi smette quando non balla più.
const ENTER_M := 1.5
const FADE_S := 0.5
## Di quanti specchi gira in un giro di ballo; con meno lampi più piano. Quanto brilla di più sul battito.
const TILES_PER_TURN := 4.0
const GENTLE_TILES_PER_TURN := 1.0
const PULSE := 0.35
## Oltre, in pixel dal faro, non arriva più niente. E quanto l'immagine è più larga del campo, per quando trema.
const REACH_PX := 400.0
const MARGIN_PX := 8.0

## L'immagine con i conti, e chi li fa: si rifà solo quando passa il tempo, e solo se qualcuno balla.
var map := SubViewport.new()
var _sums := ShaderMaterial.new()
var _sheet := ColorRect.new()
var _arena: Arena
## Chi la legge.
var _materials: Array[ShaderMaterial] = []
## Dove sta ogni palla, quanto è grande e quanto riflette. Smesso il ballo restano qui finché non si spengono.
var _balls: Array[Vector4] = []
var _power := 0.0


func _init(arena: Arena) -> void:
	_materials = [arena.fog.material, EnemyView.BODY_MATERIAL, EnemyView.HANDS_MATERIAL]
	_arena = arena
	_sums.shader = MAP
	_sums.set_shader_parameter("mirror_fish", FISH)
	_sheet.material = _sums
	map.disable_3d = true
	map.transparent_bg = true
	# Con i colori soliti i conti si arrotondano, e qualche quadretto del retino cambierebbe.
	map.use_hdr_2d = true
	map.add_child(_sheet)
	arena.add_child(map, false, Node.INTERNAL_MODE_BACK)
	clear()


## Spegne tutto. Serve anche andando via: i materiali sono gli stessi per ogni campo.
func clear() -> void:
	_balls.clear()
	_power = 0.0
	map.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for material in _materials:
		material.set_shader_parameter("balls", 0)
		material.set_shader_parameter("mirror_map", null)


## Un fotogramma, a `turns` giri di ballo. Le palle sono i Banchi che stanno ballando in `views`.
func advance(delta: float, c: Combat, views: Dictionary[int, EnemyView], turns: float, gentle: bool) -> void:
	var found: Array[Vector4] = []
	for e in c.enemies:
		if e.kind == KIND and e.uid in views and views[e.uid].is_dancing() and found.size() < MOST:
			var at := views[e.uid].dance_centre()
			var lit := 0.0 if c.light <= 0.0 else clampf((c.light + ENTER_M / 2.0 - e.r) / ENTER_M, 0.0, 1.0)
			found.append(Vector4(at.x, at.y, BALL_PX[views[e.uid].look], lit))
	if not found.is_empty():
		_balls = found
		_power = 1.0
	elif _power > 0.0:
		_power = maxf(0.0, _power - delta / FADE_S)
	else:
		return
	if _power == 0.0:
		clear()
		return
	var beat := fposmod(turns * BossDance.TURN, 1.0)
	var shine := _power * (1.0 if gentle else 1.0 - PULSE * beat)
	var shown := PackedVector4Array()
	shown.resize(MOST)
	for i in _balls.size():
		shown[i] = Vector4(_balls[i].x, _balls[i].y, _balls[i].z, _balls[i].w * _power)
	var from := _place_map()
	_sums.set_shader_parameter("balls", _balls.size())
	_sums.set_shader_parameter("mirror_from", from)
	_sums.set_shader_parameter("ball", shown)
	_sums.set_shader_parameter("ball_shine", shine)
	_sums.set_shader_parameter("ball_turn", turns * (GENTLE_TILES_PER_TURN if gentle else TILES_PER_TURN))
	map.render_target_update_mode = SubViewport.UPDATE_ONCE
	for material in _materials:
		material.set_shader_parameter("balls", _balls.size())
		material.set_shader_parameter("mirror_map", map.get_texture())
		material.set_shader_parameter("mirror_part", Vector4(from.x, from.y, map.size.x, map.size.y))


## Mette l'immagine sopra il campo, e restituisce dove comincia, in pixel dal faro. La misura cambia solo con la finestra.
func _place_map() -> Vector2:
	var field := _arena.fog.get_global_rect().grow(MARGIN_PX)
	var size := field.size.min(Vector2.ONE * REACH_PX * 2.0).ceil()
	if Vector2(map.size) != size:
		map.size = size
		_sheet.size = size
	return (field.position - _arena.global_position).max(Vector2.ONE * -REACH_PX).floor()


## Quante palle riflettono adesso, anche mentre si spengono.
func count() -> int:
	return _balls.size()
