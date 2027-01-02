class_name CommandRow
extends HBoxContainer
## La riga degli ordini, in combattimento: cosa fa un tocco con l'eroe attivo, e "Auto" per restituirgli il
## comando. Per il Becchino, il Pescatore e il Cieco è il pulsante della Fossa, dell'amo o della lampada, che si riempie
## mentre si ricarica. Quello dell'amo è anche un interruttore: automatico o manuale.

signal fossa_requested
signal auto_requested

## Per quanto si legge perché la Fossa non si è aperta.
const REFUSAL_S := 1.5
const REASONS := {&"recharge": "presto", &"nobody": "nessuno", &"empty": "vuota", &"far": "lontano", &"heavy": "pesante"}
## Gli ordini che hanno un pulsante.
const WITH_BUTTON: Array[StringName] = [&"fossa", &"amo", &"spegni"]

## Per quanto si legge un avviso.
const NOTICE_S := 1.8

var _refusal := &""
var _refusal_left := 0.0
## Di cosa parla l'avviso, e cosa dice. Vuoto se non ce n'è.
var _notice_title := ""
var _notice := ""
var _notice_left := 0.0


func _ready() -> void:
	%Auto.text = Db.text("ordini.auto")
	%Fossa.pressed.connect(fossa_requested.emit)
	%Auto.pressed.connect(auto_requested.emit)


## Si può chiamare a ogni fotogramma. Con `on` falso si legge soltanto.
func show_state(c: Combat, on: bool) -> void:
	var kind := Orders.kind_for(c.state.active())
	var ordered := c.attacks.has_order()
	var has_button := kind in WITH_BUTTON
	%Fossa.visible = has_button
	%Hint.visible = not has_button
	# L'amo non ne ha bisogno: il suo pulsante fa da interruttore.
	%Auto.visible = ordered and not c.attacks.is_hook_by_hand()
	if kind == &"spegni":
		_show_lamp(c.attacks)
	elif has_button and kind == &"amo" and c is Duel and (c as Duel).is_open():
		_show_line(c as Duel)
	elif has_button:
		_show_button(c.attacks, kind, ordered)
	else:
		%Hint.text = Db.text("ordini.%s.%s" % [Db.character(c.state.active()).abilita.id, "attivo" if ordered else "guida"]
				+ (".duello" if c is Duel and (c as Duel).is_open() else ""))
	if not _notice.is_empty():
		_show_notice(has_button)
	_enable(on)


## Niente ordini fino al prossimo show_state().
func lock() -> void:
	_enable(false)


## Dice per un attimo perché la Fossa non si è aperta, recharge o nobody, o che non ha preso nessuno, empty. Con &"" smette.
func refuse(why: StringName) -> void:
	_refusal = why
	_refusal_left = REFUSAL_S


## Scrive per un attimo un avviso su `title` al posto di ciò che c'è di solito. Con "" smette.
func notify(title: String, text: String) -> void:
	_notice_title = title
	_notice = text
	_notice_left = NOTICE_S


func advance(delta: float) -> void:
	_notice_left -= delta
	if _notice_left <= 0.0:
		_notice = ""
	_refusal_left -= delta
	if _refusal_left <= 0.0:
		_refusal = &""


## Nel riquadro della Fossa prende anche il posto del titolo, o sembrerebbe parlare di lei.
func _show_notice(in_fossa: bool) -> void:
	if in_fossa:
		%FossaTitle.text = _notice_title
		%FossaTitle.theme_type_variation = &"Warm"
		%FossaNote.text = _notice
	else:
		%Hint.text = Db.text("ordini.avviso") % [_notice_title, _notice[0].to_lower() + _notice.substr(1)]


func _show_button(attacks: Attacks, kind: StringName, by_hand: bool) -> void:
	var is_hook := kind == &"amo"
	var ready := attacks.hook_ready() if is_hook else attacks.fossa_ready()
	var waiting := by_hand and ready
	# Il riquadro acceso dice che tocca a chi gioca. L'amo manuale lo resta anche mentre si ricarica.
	var lit := by_hand and (ready or is_hook)
	# Il motivo si legge solo finché è vero.
	if not by_hand and not is_hook or (ready and _refusal == &"recharge"):
		_refusal = &""
	%Charge.value = 1.0 if ready else attacks.hook_charge() if is_hook else attacks.fossa_charge()
	%Charge.theme_type_variation = &"ChargeReady" if waiting else &"Charge"
	%Fossa.theme_type_variation = &"ActiveCell" if lit else &""
	%FossaTitle.theme_type_variation = &"Warm" if lit else &""
	var state := "automatica" if not by_hand else ("pronta" if ready else "ricarica")
	%FossaTitle.text = Db.text("ordini.%s.%s" % [kind, state])
	%FossaNote.text = Db.text("ordini.%s.%s" % [kind, REASONS[_refusal] if _refusal != &"" else state + ".nota"])


## La lampada non resta in mano a chi gioca: se è pronta un tocco la spegne.
func _show_lamp(attacks: Attacks) -> void:
	var ready := attacks.lamp_ready()
	var state := "spenta" if attacks.is_lamp_off() else "pronta" if ready else "ricarica"
	if state != "ricarica":
		_refusal = &""
	%Charge.value = 0.0 if attacks.is_lamp_off() else attacks.lamp_charge()
	%Charge.theme_type_variation = &"ChargeReady" if ready else &"Charge"
	%Fossa.theme_type_variation = &"ActiveCell" if ready else &""
	%FossaTitle.theme_type_variation = &"Warm" if ready else &""
	%FossaTitle.text = Db.text("ordini.spegni." + state)
	%FossaNote.text = Db.text("ordini.spegni." + (state + ".nota" if _refusal == &"" else "presto"))


## Nel duello il pulsante molla la lenza, e si riempie mentre torna tesa.
func _show_line(duel: Duel) -> void:
	_refusal = &""
	var line := duel.line()
	var taut := line == Sfuggita.TAUT
	%Charge.value = 1.0 if taut else 1.0 - duel.line_left() if line != &"" else 0.0
	%Charge.theme_type_variation = &"ChargeReady" if taut else &"Charge"
	%Fossa.theme_type_variation = &"ActiveCell" if taut else &""
	%FossaTitle.theme_type_variation = &"Warm" if taut else &""
	var state: StringName = line if line != &"" else &"secca" if duel.is_right_moment() else &"attesa"
	%FossaTitle.text = Db.text("ordini.lenza.%s" % state)
	%FossaNote.text = Db.text("ordini.lenza.%s.nota" % state)


func _enable(on: bool) -> void:
	%Fossa.disabled = not on
	%Auto.disabled = not on
