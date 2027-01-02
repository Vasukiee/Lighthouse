class_name BestiaryScreen
extends Control
## Il bestiario: la griglia delle creature e la scheda di quella toccata.
## Chi lo usa imposta `bestiary` prima di aggiungerlo.

signal closed
## Dalla griglia a una scheda, o il contrario: sotto il dito c'è altro.
signal page_changed
## La rivincita con una Nemesi già battuta. Se ce n'era una in corso si sa già che andrà persa.
signal rematch_requested(id: StringName)
## La Veglia, nell'ordine scelto. Anche qui, ciò che era in corso va perso.
signal vigil_requested(order: Array[StringName])
## La luce della Veglia, accesa o spenta.
signal light_changed(on: bool)
## Riprende quella in corso, rivincita o Veglia.
signal resume_requested
## Si tocca una figura che suona, e quando smette a metà.
signal sounded(id: StringName)
signal hushed

const FREES_LARVAE: Array[StringName] = [&"grappolo", &"banco"]
## Quanto sono alti i due disegni in cima alla scheda.
## Quante Nemesi stanno su una riga sola, e quanto sono alte le due righe quando sono di più.
const NEMESES_IN_A_ROW := 4
const NEMESES_TWO_ROWS_PX := 158.0
const PICTURES_PX := 140.0
const TILE: PackedScene = preload("res://ui/bestiary_tile.tscn")

## Le voci del profilo, vedi Bestiary.
var bestiary := {}
## Le Nemesi incontrate: id → {level, vedi Nemeses, is_new}. Finché è vuoto niente dice che esistono.
var nemeses := {}
## La rivincita o la Veglia in corso, vedi Vigil.empty_run().
var current := Vigil.empty_run()
## La voce `veglia` del profilo. {} finché non le si è battute tutte: allora niente dice che la Veglia c'è.
var vigil := {}
var tiles: Dictionary[StringName, BestiaryTile] = {}
## Meno lampi.
var gentle := false
## Un numero a caso da 0 a 1. Senza, non succede niente.
var luck := Callable()

## La Nemesi della scheda aperta.
var _shown := &""
## Le Nemesi scelte finora per la Veglia, e i loro pulsanti.
var _order: Array[StringName] = []
var _picks: Dictionary[StringName, Button] = {}
## Chi non è a casa sua, null se ci sono tutti. E il cartello che ha lasciato.
var _visit: Visit
var _sign: Control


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
	_visit = Visit.roll(bestiary, luck)
	if _visit != null:
		_sign = Visit.make_sign()
		_sign.visible = false
		%Lit.add_child(_sign)
		_show_visit(true)
	%BellCrab.picture = %Lit
	%BellCrab.sounded.connect(sounded.emit)
	%BellCrab.hushed.connect(hushed.emit)
	_add_nemeses()
	%Rematch.pressed.connect(_ask_rematch)
	%RematchNew.text = Db.text("veglia.altra")
	%RematchNew.pressed.connect(func() -> void: rematch_requested.emit(_shown))
	%RematchCancel.text = Db.text("veglia.annulla")
	%RematchCancel.pressed.connect(_show_confirm.bind(false))
	_add_vigil()


## La Veglia: il pulsante sotto le Nemesi e la pagina in cui si sceglie l'ordine.
func _add_vigil() -> void:
	%Vigil.visible = not vigil.is_empty()
	%VigilRecord.visible = not vigil.is_empty() and vigil.done > 0
	if vigil.is_empty():
		return
	var running: bool = not current.order.is_empty()
	%Vigil.text = Db.text("veglia.nome.riprendi" if running else "veglia.nome")
	%Vigil.pressed.connect(resume_requested.emit if running else _open_vigil)
	%VigilRecord.text = Db.text("veglia.fatte") % [vigil.done, vigil.best]
	%Light.visible = vigil.done > 0
	_show_light()
	%Light.pressed.connect(func() -> void:
		vigil.light = not vigil.light
		_show_light()
		light_changed.emit(vigil.light))
	%VigilTitle.text = Db.text("veglia.nome")
	%VigilNote.text = Db.text("veglia.nota")
	%VigilWarning.visible = current.nemesis != &""
	%VigilWarning.text = _warning() if %VigilWarning.visible else ""
	%VigilStart.text = Db.text("veglia.comincia")
	%VigilStart.pressed.connect(func() -> void: vigil_requested.emit(_order))
	for id in Db.vigil_ids():
		var button := Button.new()
		button.custom_minimum_size.y = 52.0
		button.pressed.connect(_pick.bind(id))
		%VigilOrder.add_child(button)
		_picks[id] = button


## I riquadri della griglia, mentre una è da un'altra o di nuovo tutti a posto.
func _show_visit(on: bool) -> void:
	tiles[_visit.away].get_node("%Picture").kind = &"" if on else _visit.away
	tiles[_visit.host].get_node("%Picture").guest = _visit.away if on else &""


## Nella scheda di chi è via c'è il cartello, in quella di chi ospita si è in due.
func _place_visitor(id: StringName) -> void:
	var is_away := _visit != null and id == _visit.away
	for picture: CreaturePicture in [%Dark, %Lit]:
		picture.guest = _visit.away if _visit != null and id == _visit.host else &""
		if is_away:
			picture.kind = &""
	%Lit.is_empty_lit = is_away
	if _sign != null:
		_sign.visible = is_away


func _show_light() -> void:
	%Light.text = Db.text("veglia.luce.accesa" if vigil.light else "veglia.luce.spenta")


func _open_vigil() -> void:
	_order.clear()
	_show_order()
	%VigilPage.visible = true
	%Grid.visible = false
	page_changed.emit()


## Un tocco mette una Nemesi in coda, un altro la toglie. Quando ne manca una sola il suo posto è già deciso.
func _pick(id: StringName) -> void:
	if id in _order:
		_order.erase(id)
	else:
		_order.append(id)
		if _order.size() == _picks.size() - 1:
			_order.append(_picks.keys().filter(func(other: StringName) -> bool: return other not in _order)[0])
	_show_order()


func _show_order() -> void:
	for id in _picks:
		var place := _order.find(id)
		var text := Db.text("veglia.scelta") % [Db.text(Db.creature_path(id) + ".nome"),
				Db.text("personaggi.%s.nome" % Db.nemesis(id).eroe)]
		_picks[id].text = text if place < 0 else "%d.  %s" % [place + 1, text]
		_picks[id].theme_type_variation = &"" if place < 0 else &"ActiveCell"
	%VigilStart.disabled = _order.size() < _picks.size()


## Cosa si perde cominciando altro.
func _warning() -> String:
	return Db.text("veglia.conferma") % Db.text(Db.creature_path(current.nemesis) + ".nome") if current.order.is_empty() \
			else Db.text("veglia.conferma.tutte")


## Quella in corso si riprende. Un'altra prenderebbe il suo posto: prima si chiede.
func _ask_rematch() -> void:
	if _is_resumable(_shown):
		resume_requested.emit()
	elif current.nemesis == &"":
		rematch_requested.emit(_shown)
	else:
		%RematchNote.text = _warning()
		_show_confirm(true)


func _is_resumable(id: StringName) -> bool:
	return current.nemesis == id and current.order.is_empty()


func _show_confirm(on: bool) -> void:
	%RematchConfirm.visible = on
	%Rematch.visible = not on
	page_changed.emit()


## Una riga a parte: solo quelle incontrate, nell'ordine dei dati, e niente che dica quante sono.
func _add_nemeses() -> void:
	%NemesesTitle.visible = not nemeses.is_empty()
	%Nemeses.visible = not nemeses.is_empty()
	%NemesesTitle.text = Db.text("bestiario.nemesi") if not nemeses.is_empty() else ""
	# In cinque su una riga i nomi non ci stanno: si va a capo, tre per riga come le altre creature.
	if nemeses.size() > NEMESES_IN_A_ROW:
		%Nemeses.columns = 3
		%Nemeses.custom_minimum_size.y = NEMESES_TWO_ROWS_PX
	else:
		%Nemeses.columns = maxi(1, nemeses.size())
	for id in Db.nemesis_ids():
		if id not in nemeses:
			continue
		var tile: BestiaryTile = TILE.instantiate()
		%Nemeses.add_child(tile)
		tiles[id] = tile
		tile.tapped.connect(_open_nemesis.bind(id))
		tile.setup(Looks.creature(id), Db.text(Db.creature_path(id) + ".nome"), nemeses[id].is_new)


## Torna alla griglia dalla scheda o dalla pagina della Veglia. Falso se si era già lì.
func close_sheet() -> bool:
	if %VigilPage.visible:
		%VigilPage.visible = false
		%Grid.visible = true
		page_changed.emit()
		return true
	if not %Sheet.visible:
		return false
	if %RematchConfirm.visible:
		_show_confirm(false)
		return true
	_show_page(false)
	return true


func _show_page(sheet: bool) -> void:
	if not sheet:
		if _visit != null and %Lit.guest != &"":
			# Trovata: torna a casa.
			_show_visit(false)
			_visit = null
		%Move.close()
		%BellCrab.stop()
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
	_place_visitor(id)
	%BellCrab.start(known and id == BellCrab.KIND)
	_write(%Name, Db.text(path + ".nome") if known else Db.text("bestiario.ignoto"))
	_write(%Look, Db.text(path + ".aspetto") if known else Db.text("bestiario.ignoto.nota"))
	_write(%Behaviour, _behaviour(id) if faced else "")
	_show_move(id, level)
	# Chi ha una scena più alta ha il disegno già grande: gli basta un riquadro più basso.
	%Pictures.custom_minimum_size.y = PICTURES_PX - (%Move.custom_minimum_size.y - BossScene.TALL_PX if %Move.visible else 0.0)
	%Values.visible = studied
	_write(%Health, Db.text("bestiario.salute.boss" if id in Db.ids(&"boss") else "bestiario.salute") % Db.number(data.salute) if studied else "")
	_write(%Speed, Db.text("bestiario.velocita") % Db.number(data.velocita) if studied else "")
	_write(%Damage, Db.text("bestiario.danno") % [Db.number(data.danno), Db.number(data.intervallo_s)] if studied else "")
	_write(%Story, Db.text(path + ".storia") if studied else "")
	_write(%Kills, _kills(bestiary[id].kills) if known else "")
	_write(%Missing, _missing(id, level))
	%Rematch.visible = false
	%RematchConfirm.visible = false
	_show_page(true)


## Una Nemesi: il suo aspetto da subito, la storia solo dopo averla battuta, il resto a campagna finita.
func _open_nemesis(id: StringName) -> void:
	var path := Db.creature_path(id)
	var level: int = nemeses[id].level
	%Pictures.visible = true
	%Pictures.custom_minimum_size.y = PICTURES_PX
	%Dark.kind = Looks.creature(id)
	%Lit.kind = %Dark.kind
	_place_visitor(id)
	_write(%Name, Db.text(path + ".nome"))
	_write(%Look, Db.text(path + ".aspetto"))
	_write(%Behaviour, "")
	%Move.close()
	%Values.visible = false
	var story := Db.text(path + ".storia") if level >= Nemeses.BEATEN else ""
	if level >= Nemeses.WHOLE:
		story += "\n\n" + Db.text(path + ".storia.fine")
	_write(%Story, story)
	_write(%Kills, "")
	_write(%Missing, Db.text("bestiario.nemesi.manca") if level < Nemeses.BEATEN else "")
	_shown = id
	%Rematch.visible = level >= Nemeses.BEATEN
	%Rematch.text = Db.text("veglia.riprendi" if _is_resumable(id) else "veglia.rivincita")
	%RematchConfirm.visible = false
	_show_page(true)


## La mossa di un boss si vede appena lo si è incontrato, come si contrasta solo quando si legge.
func _show_move(id: StringName, level: int) -> void:
	if level < Bestiary.SEEN:
		%Move.close()
		return
	%Move.gentle = gentle
	%Move.open(id, level >= Bestiary.FACED, Db.ids(&"nemici").filter(func(other: StringName) -> bool:
		return Bestiary.level(bestiary, other) == Bestiary.UNKNOWN))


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
