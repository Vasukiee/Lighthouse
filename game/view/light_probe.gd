extends Node2D
## Prova di luce e nebbia: 60 segnaposto, raggio che oscilla, misura dei fotogrammi.
## I risultati vanno nel log (adb logcat -s godot), una riga PROVA_LUCE ogni 60 s.

const PX_PER_M := 12.0
const ENEMY_COUNT := 60
const SPAWN_M := 14.0
const ARRIVE_M := 1.2
const LIGHT_MIN_M := 3.0
const LIGHT_MAX_M := 9.0
const LIGHT_PERIOD_S := 14.0
const EDGE_M := 0.5
const WARM_UP_S := 3.0
const WINDOW_S := 60.0
const SLOW_MS := 20.0

const EYE_COLORS: Array[Color] = [
	Color("dfe9ee"), Color("7fd8a0"), Color("79c4ee"), Color("b38cf0"),
]

const PALETTE := {
	"a": Color("2b333c"), "b": Color("4a5661"), "c": Color("74828c"),
	"r": Color("14181d"), "s": Color("232a31"), "t": Color("8d8d88"),
	"u": Color("5d6062"), "w": Color("fff0c8"), "e": Color.WHITE, "y": Color("f2b45c"),
}
const BODY_ART: Array[String] = [
	"....bbb.....",
	"...bcccb....",
	"...bcccb....",
	"...abcba....",
	"..bbaaabb...",
	".bbcbbbcbb..",
	".b.bcbcb.b..",
	".b.bbcbb.bb.",
	".a.abbba..a.",
	".a..bab...a.",
	"....bab.....",
	"...ab.ba....",
	"...a...a....",
	"..aa...aa...",
]
const TOWER_ART: Array[String] = [
	".......r.......",
	"......rrr......",
	".....rrrrr.....",
	".....ywwwy.....",
	".....ywwwy.....",
	".....ywwwy.....",
	"....rrrrrrr....",
	".....ttuus.....",
	".....ttuus.....",
	".....ttuus.....",
	".....rrrrr.....",
	".....rrrrr.....",
	".....ttuus.....",
	".....ttuus.....",
	"....tttuuss....",
	"....rrrrrrr....",
	"....rrrrrrr....",
	"....tttuuss....",
	"....tttrrss....",
	"...sstrrrsss...",
	"..ssaassaasss..",
	".ssaassssaassr.",
	"rrsssrrsssrrrrr",
]
const EYE_ART: Array[String] = ["ee..ee", "ee..ee"]

var _center := Vector2.ZERO
var _time := 0.0
var _angles := PackedFloat32Array()
var _distances := PackedFloat32Array()
var _speeds := PackedFloat32Array()
var _body_sprites: Array[Sprite2D] = []
var _eye_sprites: Array[Sprite2D] = []
var _last_usec := 0
var _warm_up_ms := 0.0
var _window_ms := 0.0
var _label_ms := 0.0
var _frames := PackedFloat32Array()

@onready var _bodies: Node2D = $Bodies
@onready var _fog: ColorRect = $Fog
@onready var _tower: Sprite2D = $Tower
@onready var _eyes: Node2D = $Eyes
@onready var _label: Label = $Stats
@onready var _body_material: ShaderMaterial = _bodies.material
@onready var _fog_material: ShaderMaterial = _fog.material


## Riassume le durate dei fotogrammi, in millisecondi.
static func frame_stats(frames: PackedFloat32Array) -> Dictionary:
	var total := 0.0
	var worst := 0.0
	var slow := 0
	for ms in frames:
		total += ms
		worst = maxf(worst, ms)
		if ms > SLOW_MS:
			slow += 1
	return {
		average_fps = 1000.0 * frames.size() / total,
		min_fps = 1000.0 / worst,
		worst_ms = worst,
		slow_percent = 100.0 * slow / frames.size(),
	}


func _ready() -> void:
	_tower.texture = _texture(TOWER_ART)
	_spawn_enemies()
	_fog_material.set_shader_parameter("night", Coast.colours(Coast.NIGHT))
	get_viewport().size_changed.connect(_layout)
	_layout()
	_update_view()
	_restart_measure()


func _process(delta: float) -> void:
	_time += delta
	for i in ENEMY_COUNT:
		_distances[i] -= _speeds[i] * delta
		if _distances[i] < ARRIVE_M:
			_distances[i] = SPAWN_M
	_update_view()
	_measure()


func _notification(what: int) -> void:
	# Il tempo passato in secondo piano non è un fotogramma lento.
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_restart_measure()


func _spawn_enemies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var body_texture := _texture(BODY_ART)
	var eye_texture := _texture(EYE_ART)
	for i in ENEMY_COUNT:
		_angles.append(rng.randf() * TAU)
		_distances.append(rng.randf_range(ARRIVE_M, SPAWN_M))
		_speeds.append(rng.randf_range(0.6, 2.0))
		var body := Sprite2D.new()
		body.texture = body_texture
		body.use_parent_material = true
		_bodies.add_child(body)
		_body_sprites.append(body)
		var eyes := Sprite2D.new()
		eyes.texture = eye_texture
		eyes.scale = Vector2(0.75, 0.75)
		eyes.modulate = EYE_COLORS[i % EYE_COLORS.size()]
		_eyes.add_child(eyes)
		_eye_sprites.append(eyes)


func _layout() -> void:
	var area := get_viewport_rect().size
	_center = (area / 2.0).floor()
	_fog.size = area
	_tower.position = _center


func _update_view() -> void:
	var wave := 0.5 - 0.5 * cos(_time * TAU / LIGHT_PERIOD_S)
	var light_px := lerpf(LIGHT_MIN_M, LIGHT_MAX_M, wave) * PX_PER_M
	for shader_material: ShaderMaterial in [_body_material, _fog_material]:
		shader_material.set_shader_parameter("center_px", _center)
		shader_material.set_shader_parameter("light_px", light_px)
		shader_material.set_shader_parameter("edge_px", EDGE_M * PX_PER_M)
	_fog_material.set_shader_parameter("time_s", _time)
	for i in ENEMY_COUNT:
		var place := _center + Vector2.from_angle(_angles[i]) * _distances[i] * PX_PER_M
		_body_sprites[i].position = place
		_eye_sprites[i].position = place + Vector2(-0.5, -5.0)
		# Ogni tanto gli occhi si chiudono, ognuno con il suo ritmo.
		_eye_sprites[i].visible = fposmod(_time + i * 0.73, 3.6) > 0.14


func _restart_measure() -> void:
	_last_usec = 0
	_warm_up_ms = 0.0
	_window_ms = 0.0
	_frames.clear()


## Usa l'orologio di sistema: `delta` è livellato da Godot e nasconde gli scatti.
func _measure() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last_usec) / 1000.0
	var first := _last_usec == 0
	_last_usec = now
	if first:
		return
	if _warm_up_ms < WARM_UP_S * 1000.0:
		_warm_up_ms += ms
		return
	_frames.append(ms)
	_window_ms += ms
	_label_ms += ms
	if _label_ms >= 1000.0:
		_label_ms = 0.0
		var partial := frame_stats(_frames)
		_label.text = "media %.1f  minimo %.1f fps" % [partial.average_fps, partial.min_fps]
	if _window_ms >= WINDOW_S * 1000.0:
		var stats := frame_stats(_frames)
		print("PROVA_LUCE fotogrammi=%d media=%.2f fps minimo=%.2f fps peggiore=%.2f ms oltre_20ms=%.2f%%" % [
			_frames.size(), stats.average_fps, stats.min_fps, stats.worst_ms, stats.slow_percent])
		_frames.clear()
		_window_ms = 0.0


static func _texture(art: Array[String]) -> ImageTexture:
	var image := Image.create_empty(art[0].length(), art.size(), false, Image.FORMAT_RGBA8)
	for y in art.size():
		for x in art[y].length():
			if art[y][x] != ".":
				image.set_pixel(x, y, PALETTE[art[y][x]])
	return ImageTexture.create_from_image(image)
