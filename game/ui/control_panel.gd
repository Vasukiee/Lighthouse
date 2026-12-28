class_name ControlPanel
extends VBoxContainer
## I comandi in basso, su due pagine: Faro ed Eroe. In tutte e due, sopra c'è la luce, in preparazione,
## o la riga degli ordini, in combattimento; in fondo ci sono le linguette e "Accendi" o, in combattimento, velocità e pausa (in Slot). La pagina
## Faro ha anche le carte possedute.
## Dice cosa vuole il giocatore, non cambia la partita.

## Il cursore si muove: il valore, in metri, è solo da mostrare.
signal light_moved(m: float)
## Il dito si è alzato dal cursore.
signal light_chosen
signal buy_requested(id: StringName, from_level: int)
signal ignite_requested
## La carta di cui si legge l'effetto, &"" quando si chiude.
signal card_opened(id: StringName)
signal fossa_requested
signal auto_requested

const UPGRADE_SCENE: PackedScene = preload("res://ui/upgrade_button.tscn")
const HERO_SCENE: PackedScene = preload("res://ui/hero_button.tscn")
## Il cursore conta in decimi di metro: così 5,0 m sono 5 esatti.
const STEPS_PER_M := 10.0
## Dopo un acquisto quel pulsante ignora il secondo tocco di un doppio tocco.
const DOUBLE_TAP_S := 0.35

## I potenziamenti del faro: id → UpgradeButton.
var buttons: Dictionary[StringName, UpgradeButton] = {}
## I potenziamenti di chi è attivo, dall'alto.
var hero_buttons: Array[UpgradeButton] = []

## Id → secondi che mancano prima di poterlo comprare di nuovo.
var _resting: Dictionary[StringName, float] = {}
var _refreshing := false
## Di chi sono hero_buttons.
var _hero := &""

@onready var slider: HSlider = %Slider


func _ready() -> void:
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
	%HeroTab.toggled.connect(_show_hero_page)
	%Ignite.text = Db.text("gioco.accendi")
	%Ignite.pressed.connect(ignite_requested.emit)
	slider.value_changed.connect(_on_slider_moved)
	slider.drag_ended.connect(func(_changed: bool) -> void: light_chosen.emit())
	%Cards.opened.connect(card_opened.emit)
	%Commands.fossa_requested.connect(fossa_requested.emit)
	%Commands.auto_requested.connect(auto_requested.emit)


## Passa dai comandi della preparazione a quelli del combattimento, o viceversa.
func show_fight(fighting: bool) -> void:
	%LightRow.visible = not fighting
	%Commands.visible = fighting
	%Ignite.visible = not fighting
	%Slot.visible = fighting
	%Cards.close()


func show_state(s: RunState) -> void:
	_show_hero(s)
	_refreshing = true
	slider.min_value = roundi(s.min_light() * STEPS_PER_M)
	slider.max_value = roundi(s.max_light() * STEPS_PER_M)
	slider.value = roundi(s.light * STEPS_PER_M)
	_refreshing = false
	%MinLight.text = Db.text("gioco.metri") % Db.number(s.min_light())
	%MaxLight.text = Db.text("gioco.metri") % Db.number(s.max_light())
	_show_light()
	%Cards.show_state(s)
	show_upgrades(s)


## Solo i potenziamenti: si può chiamare a ogni fotogramma.
func show_upgrades(s: RunState) -> void:
	for button in _all_buttons():
		button.show_state(s)
	_show_marks()


## La riga degli ordini: si può chiamare a ogni fotogramma. Con `on` falso si legge soltanto.
func show_orders(c: Combat, on: bool) -> void:
	%Commands.show_state(c, on)


func lock_orders() -> void:
	%Commands.lock()


## Dice perché la Fossa non si è aperta, vedi CommandRow.refuse().
func refuse_fossa(why: StringName) -> void:
	%Commands.refuse(why)


## Spegne i potenziamenti fino al prossimo show_state().
func lock_upgrades() -> void:
	for button in _all_buttons():
		button.enable(false)
	_show_marks()


## La luce scelta, in metri.
func light_m() -> float:
	return slider.value / STEPS_PER_M


func advance(delta: float) -> void:
	%Commands.advance(delta)
	for id: StringName in _resting.keys():
		_resting[id] -= delta
		if _resting[id] <= 0.0:
			_resting.erase(id)


func _all_buttons() -> Array[UpgradeButton]:
	return buttons.values() + hero_buttons


## I potenziamenti di chi è attivo e quando li perderà.
func _show_hero(s: RunState) -> void:
	if _hero != s.active():
		_hero = s.active()
		var ids := Db.hero_upgrades_of(_hero)
		for i in hero_buttons.size():
			hero_buttons[i].setup(ids[i])
	var last := s.rounds_of(_hero).y
	var leaving := s.round == last
	%Note.text = Db.text("gioco.eroe.ultimo") if leaving else Db.text("gioco.eroe.perde") % last
	%Note.theme_type_variation = &"Price" if leaving else &"Small"


func _show_hero_page(on: bool) -> void:
	%HeroPage.visible = on
	%TowerPage.visible = not on
	# Le icone per chiudere la carta aperta stanno nella pagina Faro.
	%Cards.close()
	_show_marks()


## Un segno fermo sulla linguetta dell'altra pagina, se lì si può comprare qualcosa.
func _show_marks() -> void:
	var can_press := func(button: UpgradeButton) -> bool: return not button.disabled
	%TowerMark.visible = %HeroPage.visible and buttons.values().any(can_press)
	%HeroMark.visible = %TowerPage.visible and hero_buttons.any(can_press)


func _buy(button: UpgradeButton) -> void:
	if button.id in _resting:
		return
	_resting[button.id] = DOUBLE_TAP_S
	buy_requested.emit(button.id, button.level)


func _on_slider_moved(_value: float) -> void:
	if _refreshing:
		return
	_show_light()
	light_moved.emit(light_m())


func _show_light() -> void:
	%Light.text = Db.text("gioco.luce") % ("%.1f" % light_m()).replace(".", ",")
