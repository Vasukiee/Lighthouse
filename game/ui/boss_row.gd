class_name BossRow
extends HBoxContainer
## Gli occhi dei boss, senza nome: un gruppo per blocco di round, nell'ordine in cui arrivano. Chi arriva insieme sta
## nello stesso gruppo. Gli occhi restano della misura che hanno in gioco: fa parte di come si riconoscono.

## Tra gli occhi di chi arriva insieme.
const TOGETHER_PX := 11
## La linea che li unisce.
const LINE_PX := 2.0
const LINE_COLOR := Color(0.639, 0.42, 0.169)

## Lo spazio di un gruppo. Con larghezza 0 i gruppi si dividono la riga.
@export var cell := Vector2(56, 40)
## Sotto ogni gruppo si legge il suo round.
@export var shows_rounds := false


## Cosa si legge sopra i boss di una notte.
static func title(night: int) -> String:
	var together := Nights.together(night).size()
	if together > 0:
		return Db.text("campagna.boss.insieme.%d" % (together + 1))
	return Db.text("campagna.boss.solo" if Nights.bosses(night).size() == 1 else "campagna.boss")


## `together`: chi arriva con l'ultimo di `order`.
func show_bosses(order: Array[StringName], together: Array[StringName]) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for i in order.size():
		var kinds: Array[StringName] = [order[i]]
		if i == order.size() - 1:
			kinds.append_array(together)
		_add_group(kinds, (i + 1) * Db.rules().partita.round_per_blocco, not together.is_empty())


## `with_line`: in questa riga qualcuno arriva insieme.
func _add_group(kinds: Array[StringName], round_number: int, with_line: bool) -> void:
	var group := VBoxContainer.new()
	group.mouse_filter = MOUSE_FILTER_IGNORE
	# Accanto ai ritratti, più alti, gli occhi stanno a metà.
	group.alignment = ALIGNMENT_CENTER
	group.add_theme_constant_override("separation", 0)
	if cell.x == 0.0:
		group.size_flags_horizontal = SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.name = "Eyes"
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.alignment = ALIGNMENT_CENTER
	row.custom_minimum_size = cell
	row.add_theme_constant_override("separation", TOGETHER_PX)
	group.add_child(row)
	for kind in kinds:
		var eyes := TextureRect.new()
		eyes.texture = EnemyView.eyes_texture(kind)
		eyes.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		eyes.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(eyes)
	if with_line:
		# Ce l'ha anche chi arriva da solo, trasparente: così i gruppi restano alla stessa altezza.
		var line := ColorRect.new()
		line.color = LINE_COLOR if kinds.size() > 1 else Color.TRANSPARENT
		line.custom_minimum_size.y = LINE_PX
		line.mouse_filter = MOUSE_FILTER_IGNORE
		group.add_child(line)
	if shows_rounds:
		var label := Label.new()
		label.name = "Round"
		label.text = Db.text("ordine.round") % round_number
		label.theme_type_variation = &"Small"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		group.add_child(label)
	add_child(group)
