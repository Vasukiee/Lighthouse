class_name TowerUpgrades
extends Node2D
## I potenziamenti del faro comprati, disegnati sul faro e attorno: Mura, Lente, Riparazione, Riserva e Sale. Solo
## grafica: i disegni li fa tools/make_tower.gd da tools/tower_art.gd. Sta nello stesso punto della torre e subito
## dopo di lei, così le sta davanti.

## Quanti aspetti ha ogni potenziamento: cambia ai livelli 1, 3 e 5.
const STAGES := 3
const PARTS: Array[StringName] = [&"riparazione", &"mura", &"riserva"]
## Gli aspetti della torre. Le porte con la lampada accesa; `fioco` e `brace` mentre si spegne; `spento` ancora nel
## chiaro, `buio` quando intorno non c'è più luce.
const KINDS: Array[StringName] = [&"acceso", &"socchiuso", &"aperto", &"fioco", &"brace", &"spento", &"buio", &"giorno"]
const TOWERS: Texture2D = preload("res://art/faro_torri.png")
## La stessa, con le ossa.
const BONES: Texture2D = preload("res://art/faro_ossa.png")
## La torre senza potenziamenti.
const PLAIN: Texture2D = preload("res://art/faro.png")
## Il riquadro di ponteggio, mura e barili, con il centro del faro al centro.
const PART_CELL := Vector2i(63, 35)
const FALL_FRAMES := 6
## Al buio mura e legno restano una sagoma: tra i nemici non c'è niente di chiaro che non siano occhi.
const DARK := Color(0.20, 0.25, 0.31)
## I ritagli hanno il centro a metà di un quadretto: spostati di un niente, a ogni misura dello schermo un pixel cade
## sempre nello stesso quadretto. Come in Coast.
const NUDGE := Vector2.ONE * Coast.NUDGE_PX
## Tra quali raggi di luce, in pixel, passano dal buio al chiaro.
const DIM_PX := Vector2(12.0, 36.0)

## Vero se il faro porta l'aspetto delle ossa, vedi Looks. In partita non cambia niente.
var bones := Looks.bones:
	set(value):
		bones = value
		_towers.clear()
		_show()
## Quanto la lampada illumina le parti, da 0 a 1. Il raggio della luce conta già da solo.
var lamp := 1.0:
	set(value):
		lamp = value
		_shade()
## Quanto è giorno, da 0 a 1: di giorno le parti si vedono anche senza lampada.
var day := 0.0:
	set(value):
		day = value
		_shade()
var tint := Color.WHITE:
	set(value):
		tint = value
		_shade()

var _stages: Dictionary[StringName, int] = {}
var _tower: Sprite2D
var _light_px := INF
var _hit := Color.WHITE
var _towers: Dictionary[StringName, AtlasTexture] = {}

@onready var salt: Sprite2D = $Salt
## Le costole che passano davanti al ponteggio. Le altre sono nel disegno della torre.
@onready var _ribs: Sprite2D = $Ribs
@onready var _parts: Dictionary[StringName, Sprite2D] = {
	&"riparazione": $Scaffold, &"mura": $Walls, &"riserva": $Barrels,
}


func _ready() -> void:
	for id in _parts:
		_parts[id].hframes = FALL_FRAMES
		_parts[id].vframes = PARTS.size() * STAGES
		_parts[id].offset = NUDGE
	_ribs.hframes = FALL_FRAMES
	_ribs.offset = NUDGE
	salt.material.set_shader_parameter("band_px", Db.upgrade(&"sale").fascia_m * Arena.PX_PER_M)
	_show()


## L'aspetto di un livello, da 0 a STAGES.
static func stage(level: int) -> int:
	return ceili(level / 2.0)


## `tower` è la torre a cui stanno attorno: con la Lente cambia disegno.
func setup(tower: Sprite2D) -> void:
	_tower = tower
	_show()


## `levels`: id del potenziamento → livello. Quelli che mancano valgono 0.
func show_levels(levels: Dictionary) -> void:
	var stages: Dictionary[StringName, int] = {}
	for id: StringName in levels:
		stages[id] = stage(levels[id])
	if stages == _stages:
		return
	_stages = stages
	_towers.clear()
	_show()


func set_light(light_px: float) -> void:
	_light_px = light_px
	_shade()


## Mura, ponteggio e costole tremano con la torre e hanno il suo lampo. I barili sono a terra, un po' più in là: fermi.
func follow() -> void:
	for id: StringName in [&"riparazione", &"mura"]:
		_parts[id].position.x = _tower.position.x
	_ribs.position.x = _tower.position.x
	if _tower.modulate != _hit:
		_hit = _tower.modulate
		_shade()


## Mette alla torre uno degli aspetti di KINDS, con la lanterna comprata.
func show_tower(kind: StringName) -> void:
	_tower.texture = tower_image(kind)
	_tower.offset = NUDGE


## La torre con la lanterna comprata, senza mura né ponteggio. Sempre 23×31 quadretti, quattro in più per lato di
## faro.png: centrata, sta nello stesso posto. La riga 0 di faro.png qui è la 4.
func tower_image(kind: StringName) -> Texture2D:
	if kind not in _towers:
		var picture := AtlasTexture.new()
		picture.atlas = BONES if bones else TOWERS
		var cell := TOWERS.get_size() / Vector2(STAGES + 1, KINDS.size())
		picture.region = Rect2(Vector2(_stage(&"lente"), KINDS.find(kind)) * cell, cell)
		_towers[kind] = picture
	return _towers[kind]


## Fa crollare mura, ponteggio, barili e costole: da 0, interi, a 1, un mucchietto ai piedi di ognuno.
func collapse(amount: float) -> void:
	var frame := roundi(clampf(amount, 0.0, 1.0) * (FALL_FRAMES - 1))
	for id in _parts:
		_parts[id].frame_coords.x = frame
	_ribs.frame = frame


## Dove passa chi esce dalla porta prima di girare a destra, dal centro del faro: con le mura o il ponteggio va dritto
## fino a fuori dal varco, davanti ai barili. Senza niente intorno può girare subito.
func way_out() -> Vector2:
	return Vector2(0.0, 15.0 if _stage(&"mura") > 0 or _stage(&"riparazione") > 0 else 8.5)


func _stage(id: StringName) -> int:
	return _stages.get(id, 0)


func _show() -> void:
	if not is_node_ready():
		return
	for id in _parts:
		var part := _parts[id]
		part.visible = _stage(id) > 0
		part.frame_coords = Vector2i(0, PARTS.find(id) * STAGES + maxi(_stage(id), 1) - 1)
	_ribs.visible = bones and _stage(&"riparazione") > 0
	_ribs.frame = 0
	salt.visible = _stage(&"sale") > 0
	salt.material.set_shader_parameter("stage", float(_stage(&"sale")))
	if _tower != null:
		show_lit()


## Rimette alla torre il disegno di sempre: con la lampada accesa e la porta chiusa.
func show_lit() -> void:
	if _stage(&"lente") == 0 and not bones:
		_tower.texture = PLAIN
		_tower.offset = Vector2.ZERO
	else:
		show_tower(&"acceso")


func _shade() -> void:
	if not is_node_ready():
		return
	var lit := maxf(day, lamp * smoothstep(DIM_PX.x, DIM_PX.y, _light_px))
	var shade := DARK.lerp(Color.WHITE, lit) * tint
	for id in _parts:
		_parts[id].modulate = shade if id == &"riserva" else shade * _hit
	_ribs.modulate = shade * _hit
