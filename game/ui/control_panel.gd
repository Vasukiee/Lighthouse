class_name ControlPanel
extends VBoxContainer
## I comandi in basso, su due pagine: Faro, che ha anche le carte possedute, ed Eroe.
## In tutte e due sopra c'è la luce, in preparazione, o la riga degli ordini, in combattimento, e accanto
## l'artefatto, se ce n'è uno. In fondo ci sono le linguette e "Accendi" o, in combattimento, velocità e pausa (in Slot).
## In preparazione c'è una terza pagina, Luce, che dice cosa accende la luce scelta: si comincia da lì, la
## riapre il tocco su una luce e la chiudono le linguette o il combattimento.
## Dice cosa vuole il giocatore, non cambia la partita.

## Toccata una luce, anche se era già quella scelta.
signal light_chosen(mode: StringName)
## Come light_chosen, ma arriva dopo: la partita ha già la luce nuova.
signal light_previewed(mode: StringName)
signal buy_requested(id: StringName, from_level: int)
signal ignite_requested
## La carta di cui si legge l'effetto, &"" quando si chiude.
signal card_opened(id: StringName)
signal fossa_requested
signal auto_requested
## In combattimento lo si usa, in preparazione si legge cosa fa.
signal artifact_pressed

const UPGRADE_SCENE: PackedScene = preload("res://ui/upgrade_button.tscn")
const BAND_SCENE: PackedScene = preload("res://ui/band_row.tscn")
const PRICE_SCENE: PackedScene = preload("res://ui/light_price.tscn")
const HERO_SCENE: PackedScene = preload("res://ui/hero_button.tscn")
## Dopo un acquisto quel pulsante ignora il secondo tocco di un doppio tocco.
const DOUBLE_TAP_S := 0.35
## Quanto è alto il pulsante di una luce, e quanto dove sotto c'è anche il prezzo.
const LIGHT_PX := 48.0
const PAID_LIGHT_PX := 64.0
## Quanto si vede l'artefatto già usato.
const USED_ALPHA := 0.35

## I potenziamenti del faro: id → UpgradeButton.
var buttons: Dictionary[StringName, UpgradeButton] = {}
## I potenziamenti di chi è attivo, dall'alto.
var hero_buttons: Array[UpgradeButton] = []
## Cosa accende la luce scelta, dal Cuore al Bordo.
var band_rows: Array[BandRow] = []
## Il buio, sotto le altre: si legge solo se per qualcuno vale come una fascia.
var dark_row: BandRow

## Id → secondi che mancano prima di poterlo comprare di nuovo.
var _resting: Dictionary[StringName, float] = {}
## Di chi sono hero_buttons.
var _hero := &""

## Luce → il suo pulsante, dalla più stretta.
@onready var light_buttons: Dictionary[StringName, Button] = {
	&"stretta": %Stretta, &"media": %Media, &"larga": %Larga,
}
## La linguetta della pagina da riaprire quando si chiude quella della luce.
@onready var _last_tab: Button = %TowerTab


func _ready() -> void:
	for band in Bands.ALL:
		band_rows.append(_add_band(band))
	dark_row = _add_band(Bands.DARK)
	for id in Db.ids(&"potenziamenti"):
		var button: UpgradeButton = UPGRADE_SCENE.instantiate()
		%TowerPage.add_child(button)
		button.setup(id)
		button.pressed.connect(_buy.bind(button))
		buttons[id] = button
	# L'ultimo posto della griglia è delle carte.
	%TowerPage.move_child(%Corner, -1)
	for i in Db.hero_upgrades_of(Db.ids(&"personaggi")[0]).size():
		var button: UpgradeButton = HERO_SCENE.instantiate()
		%HeroPage.add_child(button)
		button.pressed.connect(_buy.bind(button))
		hero_buttons.append(button)
	%HeroPage.move_child(%Note, -1)
	%TowerTab.text = Db.text("gioco.pagina.faro")
	%HeroTab.text = Db.text("gioco.pagina.eroe")
	for tab: Button in [%TowerTab, %HeroTab]:
		tab.toggled.connect(_show_page.bind(tab))
	%Ignite.text = Db.text("gioco.accendi")
	%Ignite.pressed.connect(ignite_requested.emit)
	for mode in light_buttons:
		light_buttons[mode].add_child(PRICE_SCENE.instantiate())
		light_buttons[mode].pressed.connect(_choose_light.bind(mode))
		light_buttons[mode].toggled.connect(light_buttons[mode].get_node("Mark/Fill").set_visible)
	%Cards.opened.connect(card_opened.emit)
	%Commands.fossa_requested.connect(fossa_requested.emit)
	%Commands.auto_requested.connect(auto_requested.emit)
	%Artifact.pressed.connect(artifact_pressed.emit)


func _add_band(band: StringName) -> BandRow:
	var row: BandRow = BAND_SCENE.instantiate()
	row.band = band
	%LightPage.add_child(row)
	return row


## Passa dai comandi della preparazione a quelli del combattimento, o viceversa.
func show_fight(fighting: bool) -> void:
	%LightRow.visible = not fighting
	%Commands.visible = fighting
	%Ignite.visible = not fighting
	%Slot.visible = fighting
	if fighting and %LightPage.visible:
		_last_tab.button_pressed = true
	close_info()


func show_state(s: RunState) -> void:
	# In una rivincita non c'è niente da comprare né da scegliere: restano solo gli ordini.
	for item: Control in [%Pages, %TowerTab, %HeroTab]:
		item.visible = not s.is_vigil()
	_show_hero(s)
	var allowed := Nights.light_modes(s.night)
	var free := s.lights_now()
	for mode in light_buttons:
		var button := light_buttons[mode]
		var name_text := Db.text("luce.%s" % mode)
		# Una luce che non si può accendere resta al suo posto, spenta, e dice perché.
		button.disabled = mode not in free
		button.get_node("Mark").visible = not button.disabled
		if button.disabled:
			button.text = Db.text("gioco.luce.usata" if mode in allowed else "gioco.luce.vietata") % name_text
		else:
			button.text = Db.text("gioco.luce") % [name_text, Db.number(s.light_radius(mode)), Db.number(Bands.strength(mode))]
		_show_price(button, s, mode)
	light_buttons[s.light_mode].button_pressed = true
	# Se l'olio non basta si accende quella più stretta che paga, e il pulsante dice quale.
	var lit := OilLamp.affordable(s)
	%Ignite.text = Db.text("gioco.accendi") if lit == s.light_mode else Db.text("gioco.accendi.luce") % Db.text("luce.%s" % lit)
	for row in band_rows:
		row.show_state(s)
	dark_row.visible = s.char_order.any(func(id: StringName) -> bool: return Db.character(id).fascia == Bands.DARK)
	if dark_row.visible:
		dark_row.show_state(s)
	%Cards.show_state(s)
	%Artifact.visible = s.artifact != &""
	if s.artifact != &"":
		%ArtifactIcon.texture = load("res://art/icona_%s.png" % s.artifact)
	show_upgrades(s)


## Sotto una luce che si paga, quanto olio vuole adesso e quanto al prossimo round. Rosso se non basta.
func _show_price(button: Button, s: RunState, mode: StringName) -> void:
	var is_paid := OilLamp.is_on(s)
	var row: Control = button.get_node("Price")
	row.visible = is_paid
	button.custom_minimum_size.y = PAID_LIGHT_PX if is_paid else LIGHT_PX
	if not is_paid:
		return
	# Lo spazio per il prezzo: una riga del tutto vuota non conta.
	button.text += "\n "
	var now := OilLamp.price(s, mode, s.round)
	var next := OilLamp.price(s, mode, s.round + 1)
	row.get_node("Now").text = Db.text("gioco.luce.gratis") if now == 0 and next == 0 else str(now)
	row.get_node("Now").theme_type_variation = &"Price" if now > s.oil else &""
	row.get_node("Icon").visible = next > 0
	row.get_node("Next").visible = next > 0 and not s.is_last_round()
	row.get_node("Next").text = Db.text("gioco.luce.poi") % next


## Solo i potenziamenti: si può chiamare a ogni fotogramma.
func show_upgrades(s: RunState) -> void:
	for button in _all_buttons():
		button.show_state(s)
	_show_marks()


## La riga degli ordini: si può chiamare a ogni fotogramma. Con `on` falso si legge soltanto.
func show_orders(c: Combat, on: bool) -> void:
	%Commands.show_state(c, on)


## Il pulsante dell'artefatto, sempre nello stesso posto: pronto ha il bordo caldo, usato è spento. Intanto che
## agisce si vede quanto gli resta. In preparazione `c` è null, con `on` falso si guarda soltanto.
func show_artifact(c: Combat, on: bool) -> void:
	var used := c != null and c.artifact_used
	%Artifact.disabled = used or not on
	%Artifact.theme_type_variation = &"ActiveCell" if c != null and not used else &""
	%ArtifactIcon.modulate.a = USED_ALPHA if used else 1.0
	%ArtifactLeft.value = Artifacts.time_left(c) if used else 0.0


## Niente ordini, e niente artefatto, fino al prossimo show_orders().
func lock_orders() -> void:
	%Commands.lock()
	%Artifact.disabled = true


## Scrive per un attimo un avviso nella riga degli ordini. Con "" smette.
func notify(title: String, text: String) -> void:
	%Commands.notify(title, text)


## Chiude la carta o l'artefatto di cui si legge l'effetto.
func close_info() -> void:
	%Cards.close()
	card_opened.emit(&"")


## Dice perché la Fossa non si è aperta, vedi CommandRow.refuse().
func refuse_fossa(why: StringName) -> void:
	%Commands.refuse(why)


## Spegne i potenziamenti fino al prossimo show_state().
func lock_upgrades() -> void:
	for button in _all_buttons():
		button.enable(false)
	_show_marks()


## La luce scelta.
func light_mode() -> StringName:
	return light_buttons.find_key(%Stretta.button_group.get_pressed_button())


func advance(delta: float) -> void:
	%Commands.advance(delta)
	for id: StringName in _resting.keys():
		_resting[id] -= delta
		if _resting[id] <= 0.0:
			_resting.erase(id)


func _all_buttons() -> Array[UpgradeButton]:
	return buttons.values() + hero_buttons


## I potenziamenti di chi è attivo, fino a quando valgono e se poi gli Occhi spesi tornano.
func _show_hero(s: RunState) -> void:
	if _hero != s.active():
		_hero = s.active()
		var ids := Db.hero_upgrades_of(_hero)
		for i in hero_buttons.size():
			hero_buttons[i].setup(ids[i])
	var last := s.rounds_of(_hero).y
	# Dopo l'ultimo eroe non entra nessuno: non c'è a chi rendere gli Occhi.
	var final := last == s.total_rounds()
	var leaving := s.round == last and not final
	%Note.text = Db.text("gioco.eroe.alba") if final else Db.text("gioco.eroe.ultimo") if leaving \
			else Db.text("gioco.eroe.fino") % last
	%Note.theme_type_variation = &"Warm" if leaving else &"Small"


func _choose_light(mode: StringName) -> void:
	light_chosen.emit(mode)
	# In combattimento i pulsanti sono nascosti, ma un secondo dito può averne ancora uno sotto.
	if not %LightRow.visible:
		return
	_open_light_page()
	light_previewed.emit(mode)


## Nessuna linguetta resta premuta: toccarne una deve sempre portare alla sua pagina.
func _open_light_page() -> void:
	for tab: Button in [%TowerTab, %HeroTab]:
		tab.set_pressed_no_signal(false)
	_set_page(%LightPage)


func _show_page(on: bool, tab: Button) -> void:
	if on:
		_last_tab = tab
		_set_page(%HeroPage if tab == %HeroTab else %TowerPage)


func _set_page(page: Control) -> void:
	for other: Control in [%LightPage, %TowerPage, %HeroPage]:
		other.visible = other == page
	# Le icone per chiudere la carta aperta stanno nella pagina Faro.
	close_info()
	_show_marks()


## Un segno fermo sulla linguetta di ogni pagina che non si vede, se lì si può comprare qualcosa.
func _show_marks() -> void:
	var can_press := func(button: UpgradeButton) -> bool: return not button.disabled
	%TowerMark.visible = not %TowerPage.visible and buttons.values().any(can_press)
	%HeroMark.visible = not %HeroPage.visible and hero_buttons.any(can_press)


func _buy(button: UpgradeButton) -> void:
	if button.id in _resting:
		return
	_resting[button.id] = DOUBLE_TAP_S
	buy_requested.emit(button.id, button.level)
