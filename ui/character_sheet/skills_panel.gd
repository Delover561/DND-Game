extends VBoxContainer
## Skill selection and local roll controls. The sheet remains the owner of navigation.
const Skills = preload("res://core/characters/character_skills.gd")
const Store = preload("res://core/saves/character_store.gd")
const Stage = preload("res://ui/character_sheet/d20_stage.gd")
const GOLD := Color("#e5c181")
const MUTED := Color("#b9a17c")
const MODES := ["normal","advantage","disadvantage"]
var character_id := ""
var attrs: Dictionary = {}
var ranks: Dictionary = {}
var level := 1
var checks: OptionButton
var mastery: OptionButton
var mode: OptionButton
var dc: SpinBox
var bonus_label: Label
var message: Label
var roll_button: Button
var dialog: AcceptDialog
var stage: Control
var dialog_heading: Label
var dialog_result: Label
var history_dialog: AcceptDialog
var history_label: Label
var history: Array[String] = []
var pending: Dictionary = {}
var pending_title := ""

func _ready() -> void:
	add_theme_constant_override("separation",6)
	var row := HBoxContainer.new()
	add_child(row)
	checks = OptionButton.new()
	checks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	checks.custom_minimum_size.x = 205
	row.add_child(checks)
	mastery = OptionButton.new()
	mastery.add_item("Без владения")
	mastery.add_item("Владение")
	mastery.add_item("Экспертиза")
	row.add_child(mastery)
	bonus_label = Label.new()
	bonus_label.custom_minimum_size.x = 55
	bonus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bonus_label.add_theme_font_size_override("font_size",22)
	row.add_child(bonus_label)
	checks.item_selected.connect(_selection_changed)
	mastery.item_selected.connect(_rank_changed)
	var actions := HBoxContainer.new()
	add_child(actions)
	mode = OptionButton.new()
	for title in ["Обычный","Преимущество","Помеха"]:
		mode.add_item(title)
	actions.add_child(mode)
	var difficulty := Label.new()
	difficulty.text = "Сл."
	difficulty.tooltip_text = "Сложность проверки. 0 — без сравнения."
	actions.add_child(difficulty)
	dc = SpinBox.new()
	dc.min_value = 0
	dc.max_value = 40
	dc.step = 1
	dc.value = 0
	dc.custom_minimum_size.x = 72
	dc.tooltip_text = "0 — без сложности"
	actions.add_child(dc)
	roll_button = Button.new()
	roll_button.text = "Бросить D20"
	roll_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roll_button.pressed.connect(_roll)
	actions.add_child(roll_button)
	var log_button := Button.new()
	log_button.text = "Журнал"
	log_button.pressed.connect(_show_history)
	actions.add_child(log_button)
	message = Label.new()
	message.add_theme_font_size_override("font_size",14)
	message.add_theme_color_override("font_color",MUTED)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(message)
	_disable(true)

func _disable(value: bool) -> void:
	checks.disabled = value
	mastery.disabled = value
	roll_button.disabled = value

func setup(id: String, attributes: Dictionary, skill_ranks: Dictionary, hero_level: int) -> void:
	if dialog != null and dialog.visible:
		dialog.hide()
	if character_id != id:
		history.clear()
	character_id = id
	attrs = attributes.duplicate(true)
	ranks = skill_ranks.duplicate(true)
	level = hero_level
	mode.select(0)
	dc.value = 0
	_disable(id.is_empty())
	_rebuild_checks("")
	message.text = "Бонус мастерства: %+d. Сложность 0 — свободная проверка." % Skills.proficiency(level)

func set_level(value: int) -> void:
	level = value
	if not character_id.is_empty():
		_rebuild_checks(_selected_id())

func _selected_id() -> String:
	if checks.selected < 0:
		return ""
	return str(checks.get_item_metadata(checks.selected))

func _rebuild_checks(keep: String) -> void:
	checks.clear()
	checks.add_separator("Характеристики")
	var first := -1
	var selected_index := -1
	for id in Skills.ATTRIBUTES:
		var index := checks.item_count
		checks.add_item("%s (%+d)" % [Skills.title(id),Skills.bonus(id,attrs,ranks,level)])
		checks.set_item_metadata(index,id)
		if first < 0:
			first = index
		if id == keep:
			selected_index = index
	checks.add_separator("Навыки")
	for id in Skills.SKILLS:
		var index := checks.item_count
		checks.add_item("%s (%+d)" % [Skills.title(id),Skills.bonus(id,attrs,ranks,level)])
		checks.set_item_metadata(index,id)
		if id == keep:
			selected_index = index
	checks.select(first if selected_index < 0 else selected_index)
	_selection_changed(checks.selected)

func _selection_changed(_index: int) -> void:
	var id := _selected_id()
	var skill := Skills.SKILLS.has(id)
	mastery.disabled = not skill or character_id.is_empty()
	mastery.select(int(ranks.get(id,0)))
	bonus_label.text = "%+d" % Skills.bonus(id,attrs,ranks,level)
	var attr: String = Skills.SKILLS[id][1] if skill else id
	var mod_value := Skills.bonus(attr,attrs,ranks,level)
	var rank := int(ranks.get(id,0))
	message.text = "%s: %+d  •  Мастерство: %+d × %d" % [Skills.title(attr),mod_value,Skills.proficiency(level),rank]

func _rank_changed(rank: int) -> void:
	var id := _selected_id()
	if character_id.is_empty() or not Skills.SKILLS.has(id):
		return
	var next := ranks.duplicate(true)
	if rank == 0:
		next.erase(id)
	else:
		next[id] = rank
	if Store.update_skills(character_id,next) != OK:
		mastery.select(int(ranks.get(id,0)))
		message.text = "Не удалось сохранить владение."
		return
	ranks = next
	_rebuild_checks(id)
	message.text += "  •  Сохранено"

func _build_dialog() -> void:
	dialog = AcceptDialog.new()
	dialog.title = "КРУГ ИСПЫТАНИЯ"
	dialog.ok_button_text = "Закрыть"
	dialog.unresizable = true
	add_child(dialog)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(460,380)
	column.add_theme_constant_override("separation",8)
	dialog.add_child(column)
	dialog_heading = Label.new()
	dialog_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialog_heading.add_theme_font_size_override("font_size",22)
	column.add_child(dialog_heading)
	stage = Stage.new()
	column.add_child(stage)
	stage.finished.connect(_finished)
	dialog_result = Label.new()
	dialog_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialog_result.add_theme_font_size_override("font_size",19)
	dialog_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_result.custom_minimum_size.y = 70
	column.add_child(dialog_result)
	dialog.visibility_changed.connect(_dialog_visibility)

func _roll() -> void:
	if character_id.is_empty() or not pending.is_empty():
		return
	var id := _selected_id()
	if not Skills.SKILLS.has(id) and not Skills.ATTRIBUTES.has(id):
		return
	if dialog == null:
		_build_dialog()
	pending_title = Skills.title(id)
	pending = Skills.roll(MODES[mode.selected],Skills.bonus(id,attrs,ranks,level),int(dc.value))
	dialog_heading.text = "Проверка: " + pending_title
	dialog_result.text = "Кубик вращается…"
	roll_button.disabled = true
	dialog.get_ok_button().disabled = true
	dialog.popup_centered()
	if not stage.begin(int(pending["face"])):
		pending.clear()
		roll_button.disabled = false
		dialog.get_ok_button().disabled = false
		dialog_result.text = "Не удалось начать бросок."

func _finished(_face: int) -> void:
	if pending.is_empty():
		return
	var first := int(pending["first"])
	var second := int(pending["second"])
	var chosen := int(pending["face"])
	var formula := "%d %s %d = %d" % [chosen,"−" if int(pending["modifier"]) < 0 else "+",absi(int(pending["modifier"])),int(pending["total"])]
	var rolls := "D20: %d" % first if second == 0 else "D20: %d / %d  →  %d" % [first,second,chosen]
	var check_text := ""
	if int(pending["dc"]) > 0:
		check_text = "  •  Сл. %d: %s" % [int(pending["dc"]),"Успех" if pending["success"] else "Неудача"]
	dialog_result.text = rolls + "\n" + formula + check_text
	var record := "%s: %s%s" % [pending_title,formula,check_text]
	message.text = record
	history.push_front(record + " (" + rolls + ")")
	if history.size() > 12:
		history.pop_back()
	pending.clear()
	roll_button.disabled = false
	dialog.get_ok_button().disabled = false

func _dialog_visibility() -> void:
	if not dialog.visible and not pending.is_empty():
		# Do not leave an in-flight animation attached to another hero.
		stage.cancel()
		pending.clear()
		roll_button.disabled = character_id.is_empty()
		dialog.get_ok_button().disabled = false
		message.text = "Бросок закрыт."

func _show_history() -> void:
	if history_dialog == null:
		history_dialog = AcceptDialog.new()
		history_dialog.title = "ЖУРНАЛ ПРОВЕРОК"
		history_dialog.ok_button_text = "Закрыть"
		add_child(history_dialog)
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(520,260)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		history_dialog.add_child(scroll)
		history_label = Label.new()
		history_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		history_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		scroll.add_child(history_label)
	history_label.text = "Бросков пока нет." if history.is_empty() else "\n\n".join(history)
	history_dialog.popup_centered()
