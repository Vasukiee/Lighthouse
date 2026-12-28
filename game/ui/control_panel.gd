class_name ControlPanel
extends VBoxContainer
## I comandi in basso. I potenziamenti ci sono sempre; in preparazione anche la luce e "Accendi", in
## combattimento le carte possedute e, in Slot, velocità e pausa.
## Dice cosa vuole il giocatore, non cambia la partita.

## Il cursore si muove: il valore, in metri, è solo da mostrare.
signal light_moved(m: float)
## Il dito si è alzato dal cursore.
signal light_chosen
signal buy_requested(id: StringName, from_level: int)
signal ignite_requested
## La carta di cui si legge l'effetto, &"" quando si chiude.
signal card_opened(id: StringName)

const UPGRADE_SCENE: PackedScene = preload("res://ui/upgrade_button.tscn")
## Il cursore conta in decimi di metro: così 5,0 m sono 5 esatti.
const STEPS_PER_M := 10.0
## Dopo un acquisto quel pulsante ignora il secondo tocco di un doppio tocco.
const DOUBLE_TAP_S := 0.35

## Id → UpgradeButton.
var buttons: Dictionary[StringName, UpgradeButton] = {}

## Id → secondi che mancano prima di poterlo comprare di nuovo.
var _resting: Dictionary[StringName, float] = {}
var _refreshing := false

@onready var slider: HSlider = %Slider


func _ready() -> void:
	for id in Db.ids(&"potenziamenti"):
		var button: UpgradeButton = UPGRADE_SCENE.instantiate()
		%Upgrades.add_child(button)
		button.setup(id)
		button.pressed.connect(_buy.bind(button))
		buttons[id] = button
	# L'ultimo posto della griglia è di "Accendi" o, in combattimento, di velocità e pausa.
	%Upgrades.move_child(%Ignite, -1)
	%Upgrades.move_child(%Slot, -1)
	%Ignite.text = Db.text("gioco.accendi")
	%Ignite.pressed.connect(ignite_requested.emit)
	slider.value_changed.connect(_on_slider_moved)
	slider.drag_ended.connect(func(_changed: bool) -> void: light_chosen.emit())
	%Cards.opened.connect(card_opened.emit)


## Passa dai comandi della preparazione a quelli del combattimento, o viceversa.
func show_fight(fighting: bool) -> void:
	%LightRow.visible = not fighting
	%Ignite.visible = not fighting
	%Cards.visible = fighting
	%Slot.visible = fighting
	%Cards.close()


func show_state(s: RunState) -> void:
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
	for button: UpgradeButton in buttons.values():
		button.show_state(s)


## Spegne i potenziamenti fino al prossimo show_state().
func lock_upgrades() -> void:
	for button: UpgradeButton in buttons.values():
		button.enable(false)


## La luce scelta, in metri.
func light_m() -> float:
	return slider.value / STEPS_PER_M


func advance(delta: float) -> void:
	for id: StringName in _resting.keys():
		_resting[id] -= delta
		if _resting[id] <= 0.0:
			_resting.erase(id)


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
