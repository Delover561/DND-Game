extends Label
## Independent lightweight UI updates; never redraws cards/readiness on ping changes.
const MUTED:=Color("#a99472")
const GOOD:=Color("#9fc68a")
const FAIR:=Color("#e5c181")
const POOR:=Color("#d58170")
var peer_id:=0
var local_mode:=false
var offline:=false

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	add_theme_font_size_override("font_size",12)
	NetworkManager.network_metrics_changed.connect(refresh)
	NetworkManager.players_updated.connect(refresh)
	NetworkManager.reconnected.connect(refresh)
	refresh()

func setup(id: int,local: bool=false,disconnected: bool=false) -> void:
	peer_id=id
	local_mode=local
	offline=disconnected
	refresh()

func refresh() -> void:
	var id:=NetworkManager.get_local_player_id() if local_mode else peer_id
	if NetworkManager.reconnecting and local_mode:
		text="Нет связи"
		add_theme_color_override("font_color",POOR)
		return
	if id<=0:
		text="—"
		add_theme_color_override("font_color",MUTED)
		tooltip_text="Нет данных о задержке."
		return
	if offline or not NetworkManager.players.has(id):
		text="Нет связи"
		add_theme_color_override("font_color",POOR)
		return
	if id==1:
		text="Хост"
		add_theme_color_override("font_color",MUTED)
		tooltip_text="Мастер — сервер игры."
		return
	var ms:=NetworkManager.ping_for(id)
	if ms<0:
		text="… мс"
		add_theme_color_override("font_color",MUTED)
		tooltip_text="Измерение задержки до мастера…"
		return
	var quality:="Хорошая" if ms<100 else ("Средняя" if ms<200 else "Высокая задержка")
	text=("●●● " if ms<100 else ("●●○ " if ms<200 else "●○○ "))+"%d мс"%ms
	add_theme_color_override("font_color",GOOD if ms<100 else (FAIR if ms<200 else POOR))
	tooltip_text="%s · средний RTT до мастера: %d мс. Оценка по задержке, не по потере пакетов."%[quality,ms]
