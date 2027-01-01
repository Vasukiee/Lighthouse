class_name ShipsScreen
extends Control
## Le due navi al largo tra cui scegliere, prima di ogni round dove ci sono. Un tocco sceglie, il pulsante apre, e non si
## torna indietro; si può anche non aprirne nessuna. In basso chi arriva in questo round, quanti Rematori aspettano la fine
## e quale eroe se li troverà davanti: è ciò che serve per decidere. Chi la usa imposta `controller`, `sfx` e `gentle` prima di aggiungerla.

## Si va al faro, con una nave aperta o senza.
signal finished

const LOOT := Color("f2b45c")
const AMBUSH := Color("e8eef1")
const DARK_MOON := Color("25323d")
## Quando si legge che cosa c'era, da che si apre, e in quanto compare.
const TOLD_AT_S := 1.3
const TOLD_S := 0.3
## Quanto restano le lune della nave andata a fondo.
const FADED := 0.3

var controller: RunController
var sfx: Sfx
var gentle := false
## La nave toccata e quella aperta, -1 se nessuna.
var marked := -1
var opened := -1

@onready var pictures: Array[ShipPicture] = [%First, %Second]


func _ready() -> void:
	var s := controller.state
	%Hud.show_state(s)
	# Qui accanto alla barra non ci sono pulsanti: arriva fino in fondo, come le navi sotto.
	%Hud.get_node("%Slot").visible = false
	%Title.text = Db.text("mappe.navi.titolo")
	%None.text = Db.text("mappe.navi.nessuna")
	%Open.text = Db.text("mappe.navi.apri")
	%Coming.text = Db.text("mappe.navi.arrivo")
	var last := s.hero_in(s.total_rounds())
	%Last.texture = Looks.portrait(last)
	%LastName.text = Db.text("mappe.navi.ultimo") % Db.text("personaggi.%s.breve" % last)
	var gift := Ships.gift(s)
	%Gift.visible = not gift.is_empty()
	if %Gift.visible:
		%Gift.text = ShipRow.gift_text(gift)
	var ships := Ships.offered(s)
	for i in pictures.size():
		pictures[i].ship = ships[i]
		pictures[i].gentle = gentle
		pictures[i].touched.connect(_mark.bind(i))
		var moons: Moons = pictures[i].get_node("Moons")
		moons.most = Ships.LEVELS
		moons.dark = DARK_MOON
		moons.label = "mappe.navi.lune"
		moons.count = ships[i].moons
	var wave := RoundGen.preview(s)
	for kind: StringName in wave.kinds + wave.bosses:
		var eyes := TextureRect.new()
		eyes.texture = EnemyView.eyes_texture(kind)
		eyes.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		eyes.mouse_filter = MOUSE_FILTER_IGNORE
		%Wave.add_child(eyes)
	%None.pressed.connect(finished.emit)
	%Open.pressed.connect(_press)
	_refresh()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	for picture in pictures:
		picture.advance(delta)
	%Hud.advance(delta)
	if opened >= 0:
		_show_told()


func _mark(index: int) -> void:
	if opened < 0:
		marked = index
		_refresh()


func _press() -> void:
	if opened >= 0:
		finished.emit()
	elif marked >= 0 and controller.open_ship(marked):
		opened = marked
		# A faro pieno la salute è diventata altro.
		pictures[opened].ship = Ships.opened(controller.state)
		if sfx != null:
			sfx.play(&"nave_agguato" if _is_ambush() else &"nave_bottino")
		_refresh()


func _is_ambush() -> bool:
	return pictures[opened].ship.ambush > 0.0


func _refresh() -> void:
	for i in pictures.size():
		var picture := pictures[i]
		if opened < 0:
			picture.become(ShipPicture.State.CHOSEN if i == marked else ShipPicture.State.SHUT)
		elif i == opened:
			picture.become(ShipPicture.State.AMBUSH if _is_ambush() else ShipPicture.State.LOOT)
		else:
			picture.become(ShipPicture.State.SUNK)
		picture.get_node("Frame").theme_type_variation = &"Chosen" if i == maxi(marked, opened) else &"Unchosen"
	%Open.disabled = opened < 0 and marked < 0
	if opened < 0:
		%Crew.text = Db.text("mappe.navi.attesa") % Ships.crew(controller.state)
		return
	var ship := pictures[opened].ship
	var told := pictures[opened].get_node("Told")
	told.get_node("What").text = ShipRow.content(ship)
	told.get_node("What").add_theme_color_override("font_color", AMBUSH if _is_ambush() else LOOT)
	told.get_node("Note").text = Db.text("mappe.navi.agguato.nota") if _is_ambush() else Db.text("mappe.navi.bottino.nota") % ship.crew
	# Lo spazio resta: le navi non si devono muovere.
	%Title.text = " "
	%None.visible = false
	%Open.text = Db.text("mappe.navi.faro")
	_show_told()


## Che cosa c'era si legge dopo averlo visto: fino ad allora anche la barra in alto e il conto restano com'erano.
func _show_told() -> void:
	var seen := clampf((pictures[opened].since - TOLD_AT_S) / TOLD_S, 0.0, 1.0)
	pictures[opened].get_node("Told").modulate.a = seen
	%Open.modulate.a = seen
	%Open.disabled = seen == 0.0
	pictures[1 - opened].get_node("Moons").modulate.a = lerpf(1.0, FADED, smoothstep(0.5, 2.0, pictures[1 - opened].since))
	if seen > 0.0:
		%Hud.show_totals(controller.state)
		%Crew.text = Db.text("mappe.navi.attesa") % Ships.crew(controller.state)
