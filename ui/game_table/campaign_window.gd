extends AcceptDialog
const Campaign = preload("res://core/saves/campaign_store.gd")
const UI = preload("res://ui/components/inventory_skin.gd")
var table: Control
var title_edit: LineEdit
var entries: ItemList
var info: Label
var status_text: Label
var overwrite: Button
var restore_preview: Button
var records: Array[Dictionary]=[]

func setup(owner: Control) -> void:
	table=owner
	title="Хроники приключений" if not table.offline else "Хроники • Предпросмотр"
	theme=UI.popup_theme(table.theme)
	ok_button_text="Закрыть"
	var root:=UI.column(self,9)
	root.custom_minimum_size.x=530
	var banner:=UI.column(UI.panel(root,Color("#30271b"),UI.LIGHT,12),4)
	UI.label(banner,"СОХРАНЕНИЕ КАМПАНИИ",21)
	UI.label(banner,"Карта · Отряд · Сокровища · Игровое время",13,UI.MUTED)
	UI.label(root,"Название",14)
	title_edit=LineEdit.new()
	title_edit.max_length=64
	title_edit.placeholder_text="Например: Тайны старого леса"
	title_edit.text=table.campaign_title()
	root.add_child(title_edit)
	_button(root,"Создать новое сохранение",_save.bind(""))
	UI.label(root,"СОХРАНЁННЫЕ КАМПАНИИ",15)
	entries=ItemList.new()
	entries.custom_minimum_size=Vector2(0,170)
	entries.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(entries)
	entries.item_selected.connect(_selected)
	info=UI.label(root,"",13,UI.MUTED)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var row:=UI.row(root)
	overwrite=_button(row,"Перезаписать выбранное",_confirm_overwrite)
	if table.offline:
		restore_preview=_button(row,"Загрузить предпросмотр",_confirm_restore)
	status_text=UI.label(root,"",13,UI.GOLD)
	status_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)
	_refresh(table.campaign_current_id())

func _button(parent: Node,label: String,cb: Callable) -> Button:
	var b:=Button.new()
	b.text=label
	b.custom_minimum_size.y=34
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _refresh(selected_id: String="") -> void:
	records=Campaign.list_saves(table.offline)
	entries.clear()
	var index:=-1
	for i in range(records.size()):
		var r:=records[i]
		entries.add_item(r["name"])
		if not r["valid"]: entries.set_item_disabled(i,true)
		if r["id"]==selected_id and r["valid"]: index=i
	overwrite.disabled=true
	if is_instance_valid(restore_preview): restore_preview.disabled=true
	info.text="Нет сохранений." if records.is_empty() else "Выберите сохранение для просмотра."
	if index>=0:
		entries.select(index)
		_selected(index)

func _selected(index: int) -> void:
	var r:=records[index]
	overwrite.disabled=not r["valid"]
	if is_instance_valid(restore_preview): restore_preview.disabled=overwrite.disabled
	if not r["valid"]: return
	info.text="%s  •  %s\nОтряд: %s"%[Time.get_datetime_string_from_unix_time(r["saved_at"],true),r["clock"],", ".join(r["names"])]

func _chosen() -> String:
	var selected:=entries.get_selected_items()
	return records[selected[0]]["id"] if not selected.is_empty() and records[selected[0]]["valid"] else ""

func _confirm_overwrite() -> void:
	var id:=_chosen()
	if id.is_empty(): return
	_ask("Перезаписать сохранение?","Предыдущая точка сохранения будет заменена текущим состоянием кампании.",_save.bind(id))

func _confirm_restore() -> void:
	var id:=_chosen()
	if not id.is_empty(): _ask("Загрузить предпросмотр?","Несохранённое состояние предпросмотра будет заменено.",_load_preview.bind(id))

func _ask(title_value: String,description: String,action: Callable) -> void:
	var d:=ConfirmationDialog.new()
	d.title=title_value
	d.dialog_text=description
	d.theme=theme
	add_child(d)
	d.confirmed.connect(func(): action.call(); d.queue_free())
	d.canceled.connect(d.queue_free)
	d.close_requested.connect(d.queue_free)
	d.popup_centered()

func _save(id: String) -> void:
	var result: Dictionary=table.campaign_save(title_edit.text,id)
	status_text.text=result.get("message", "Не удалось сохранить кампанию.")
	if result.get("ok",false): _refresh(result["id"])

func _load_preview(id: String) -> void:
	var result: Dictionary=table.campaign_load_preview(id)
	status_text.text=result.get("message","Предпросмотр загружен.")
	if result.get("ok",false):
		title_edit.text=table.campaign_title()
		_refresh(id)
