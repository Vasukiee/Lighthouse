class_name BestiaryScreen
extends Control
## Il bestiario: la griglia delle creature e la scheda di quella toccata.
## Chi lo usa imposta `bestiary` prima di aggiungerlo.

signal closed
## Dalla griglia a una scheda, o il contrario: sotto il dito c'è altro.
signal page_changed

const FREES_LARVAE: Array[StringName] = [&"grappolo", &"banco"]
const TILE: PackedScene = preload("res://ui/bestiary_tile.tscn")

## Le voci del profilo, vedi Bestiary.
var bestiary := {}
## Le Nemesi incontrate: id → {level, vedi Nemeses, is_new}. Finché è vuoto niente dice che esistono.
var nemeses := {}
var tiles: Dictionary[StringName, BestiaryTile] = {}


func _ready() -> void:
	%Title.text = Db.text("bestiario.titolo")
	%Count.text = Db.text("bestiario.conto") % [Bestiary.discovered_count(bestiary), Bestiary.ids().size()]
	%Close.text = Db.text("bestiario.chiudi")
	%Close.pressed.connect(func() -> void:
		if not close_sheet():
			closed.emit())
	for id in Bestiary.ids():
		var tile: BestiaryTile = TILE.instantiate()
		%Tiles.add_child(tile)
		tiles[id] = tile
		tile.tapped.connect(_open_sheet.bind(id))
		if Bestiary.level(bestiary, id) == Bestiary.UNKNOWN:
			tile.setup(&"", Db.text("bestiario.ignoto"), false)
		else:
			tile.setup(id, Db.text(Db.creature_path(id) + ".nome"), Bestiary.is_new(bestiary, id))
	_add_nemeses()


## Una riga a parte: solo quelle incontrate, nell'ordine dei dati, e niente che dica quante sono.
func _add_nemeses() -> void:
	%NemesesTitle.visible = not nemeses.is_empty()
	%Nemeses.visible = not nemeses.is_empty()
	%NemesesTitle.text = Db.text("bestiario.nemesi") if not nemeses.is_empty() else ""
	for id in Db.nemesis_ids():
		if id not in nemeses:
			continue
		var tile: BestiaryTile = TILE.instantiate()
		%Nemeses.add_child(tile)
		tiles[id] = tile
		tile.tapped.connect(_open_nemesis.bind(id))
		tile.setup(Looks.creature(id), Db.text(Db.creature_path(id) + ".nome"), nemeses[id].is_new)


## Torna dalla scheda alla griglia. Falso se nessuna scheda era aperta.
func close_sheet() -> bool:
	if not %Sheet.visible:
		return false
	_show_page(false)
	return true


func _show_page(sheet: bool) -> void:
	%Sheet.visible = sheet
	%Grid.visible = not sheet
	page_changed.emit()


## Ciò che non si sa ancora resta vuoto: nella scheda non c'è nemmeno nascosto.
func _open_sheet(id: StringName) -> void:
	var level := Bestiary.level(bestiary, id)
	var known := level >= Bestiary.SEEN
	var faced := level >= Bestiary.FACED
	var studied := level >= Bestiary.STUDIED
	var path := Db.creature_path(id)
	var data := Db.boss(id) if id in Db.ids(&"boss") else Db.enemy(id)
	%Pictures.visible = known
	%Dark.kind = id if known else &""
	%Lit.kind = %Dark.kind
	_write(%Name, Db.text(path + ".nome") if known else Db.text("bestiario.ignoto"))
	_write(%Look, Db.text(path + ".aspetto") if known else Db.text("bestiario.ignoto.nota"))
	_write(%Behaviour, _behaviour(id) if faced else "")
	%Values.visible = studied
	_write(%Health, Db.text("bestiario.salute.boss" if id in Db.ids(&"boss") else "bestiario.salute") % Db.number(data.salute) if studied else "")
	_write(%Speed, Db.text("bestiario.velocita") % Db.number(data.velocita) if studied else "")
	_write(%Damage, Db.text("bestiario.danno") % [Db.number(data.danno), Db.number(data.intervallo_s)] if studied else "")
	_write(%Story, Db.text(path + ".storia") if studied else "")
	_write(%Kills, _kills(bestiary[id].kills) if known else "")
	_write(%Missing, _missing(id, level))
	_show_page(true)


## Una Nemesi: il suo aspetto da subito, la storia solo dopo averla battuta, il resto a campagna finita.
func _open_nemesis(id: StringName) -> void:
	var path := Db.creature_path(id)
	var level: int = nemeses[id].level
	%Pictures.visible = true
	%Dark.kind = Looks.creature(id)
	%Lit.kind = %Dark.kind
	_write(%Name, Db.text(path + ".nome"))
	_write(%Look, Db.text(path + ".aspetto"))
	_write(%Behaviour, "")
	%Values.visible = false
	var story := Db.text(path + ".storia") if level >= Nemeses.BEATEN else ""
	if level >= Nemeses.WHOLE:
		story += "\n\n" + Db.text(path + ".storia.fine")
	_write(%Story, story)
	_write(%Kills, "")
	_write(%Missing, Db.text("bestiario.nemesi.manca") if level < Nemeses.BEATEN else "")
	_show_page(true)


## Chi libera larve non ne fa il nome a chi non ne ha ancora vista una.
func _behaviour(id: StringName) -> String:
	var path := Db.creature_path(id) + ".comportamento"
	if id in FREES_LARVAE and Bestiary.level(bestiary, &"larva") == Bestiary.UNKNOWN:
		path += ".senza_larva"
	return Db.text(path)


func _write(label: Label, text: String) -> void:
	label.text = text
	label.visible = not text.is_empty()


func _kills(kills: int) -> String:
	if kills > Hud.MAX_SHOWN:
		return Db.text("bestiario.uccisioni.tante") % Hud.MAX_SHOWN
	return Db.text("bestiario.uccisioni") % kills


## Quante uccisioni servono per sapere altro, "" se si sa tutto o non si sa ancora nulla.
func _missing(id: StringName, level: int) -> String:
	var missing := Bestiary.missing_kills(bestiary, id)
	if missing == 0:
		return ""
	return Db.text("bestiario.manca.comportamento" if level == Bestiary.SEEN else "bestiario.manca.storia") % missing
