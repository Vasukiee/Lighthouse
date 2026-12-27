class_name PrepPanel
extends VBoxContainer
## La preparazione: luce, potenziamenti e "Accendi". Dice cosa vuole il giocatore, non cambia la partita.

## Il cursore si muove: il valore, in metri, è solo da mostrare.
signal light_moved(m: float)
## Il dito si è alzato dal cursore.
signal light_chosen
signal buy_requested(id: StringName, from_level: int)
signal ignite_requested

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
	# "Accendi" prende l'ultimo posto della griglia.
	%Upgrades.move_child(%Ignite, -1)
	%Ignite.text = Db.text("gioco.accendi")
	%Ignite.pressed.connect(ignite_requested.emit)
	slider.value_changed.connect(_on_slider_moved)
	slider.drag_ended.connect(func(_changed: bool) -> void: light_chosen.emit())


func show_state(s: RunState) -> void:
	_refreshing = true
	slider.min_value = roundi(s.min_light() * STEPS_PER_M)
	slider.max_value = roundi(s.max_light() * STEPS_PER_M)
	slider.value = roundi(s.light * STEPS_PER_M)
	_refreshing = false
	%MinLight.text = Db.text("gioco.metri") % Db.number(s.min_light())
	%MaxLight.text = Db.text("gioco.metri") % Db.number(s.max_light())
	_show_light()
	for button: UpgradeButton in buttons.values():
		button.show_state(s)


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
