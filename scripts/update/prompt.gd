extends Control
## One surface for both menus. VersionClient owns every network and update action.
signal dismissed
const Art=preload("res://scripts/presentation/manga.gd")
var client
var lobby:=false
var badge:Button
var modal:Control
var title:Label
var status:Label
var details:Label
var primary:Button
var later:Button
var bar:ProgressBar
var _previous:Control

func _ready() -> void:
	if not client:client=VersionClient
	name="UpdatePrompt"
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index=15
	Art.theme_for(self,670)
	badge=_button(self,Rect2(354,25,153,33) if lobby else Rect2(240,12,160,32),open)
	modal=ColorRect.new()
	modal.color=Color("030b19cf")
	modal.hide()
	add_child(modal)
	modal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	modal.draw.connect(_panel)
	title=_label(modal,Rect2(121,74,392,34),22,Art.PAPER)
	status=_label(modal,Rect2(121,112,396,39),13,Art.CYAN)
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var scroll:=ScrollContainer.new()
	scroll.position=Vector2(121,156)
	scroll.size=Vector2(396,61)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	modal.add_child(scroll)
	details=_label(scroll,Rect2(),12,Art.DIM)
	details.clip_text=false
	details.size_flags_horizontal=SIZE_EXPAND_FILL
	details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	bar=ProgressBar.new()
	bar.position=Vector2(121,225)
	bar.show_percentage=false
	for key in ["fill","background"]:
		var paint:=StyleBoxFlat.new()
		paint.bg_color=Art.CYAN if key=="fill" else Color("273951")
		bar.add_theme_stylebox_override(key,paint)
	modal.add_child(bar)
	bar.size=Vector2(396,6)
	later=_button(modal,Rect2(120,245,158,38),dismiss)
	primary=_button(modal,Rect2(292,245,225,38),_action)
	Art.button(primary,Art.CYAN,Art.GOLD,15)
	primary.add_theme_color_override("font_disabled_color",Art.INK)
	for b in [primary,later]:
		var other:=later if b==primary else primary
		b.focus_next=b.get_path_to(other)
		b.focus_previous=b.focus_next
		for side in 4:b.set_focus_neighbor(side,b.focus_next)
	client.status_changed.connect(refresh)
	visibility_changed.connect(refresh)
	refresh()

func _panel() -> void:
	Art.skew(modal,103,64,448,249,Art.CORAL,-16.)
	Art.skew(modal,103,59,444,248,Art.NAVY,-16.,Art.CYAN,2.)

	Art.tone(modal,Vector2(441,68),18,6,Color("70e9e320"))
	Art.skew(modal,107,80,5,23,Art.GOLD)

func _button(host:Control,rect:Rect2,fn:Callable)->Button:
	var b:=Button.new()
	b.position=rect.position
	b.size=rect.size
	b.pressed.connect(fn)
	host.add_child(b)
	Art.button(b,Art.NAVY,Art.GOLD,13)
	return b

func _label(host:Control,rect:Rect2,px:int,hue:Color)->Label:
	var l:=Label.new()
	l.position=rect.position
	l.size=rect.size
	l.clip_text=true
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",hue)
	host.add_child(l)
	return l

func opened()->bool:
	return is_instance_valid(modal) and modal.is_visible_in_tree()

func open()->void:
	if not opened():_previous=get_viewport().gui_get_focus_owner()
	modal.show()
	refresh()
	later.grab_focus()

func dismiss()->void:
	if not opened():return
	modal.hide()
	dismissed.emit()
	if is_instance_valid(_previous) and _previous.is_visible_in_tree():_previous.grab_focus()

func _action()->void:
	if client.busy:return
	if client.ready_to_apply:client.apply_update()
	elif client.update_available:client.download_update()
	else:client.check_latest(true)
	refresh()

func refresh()->void:
	if not is_instance_valid(modal) or not is_visible_in_tree():return
	var enabled:bool=not client.has_method("updates_enabled") or client.updates_enabled()
	var kind:String=client.update_kind() if client.has_method("update_kind") else ""
	var ready:bool=client.ready_to_apply
	var blocked:bool=client.required
	var newer:bool=client.update_available
	var busy:bool=client.busy
	var key:="ready" if ready else "required" if blocked else "available" if newer else ""
	badge.text="正在更新 %d%%"%client.progress if busy and client.progress>=0 else "检查中…" if busy else "更新已就绪" if ready else "联机需更新" if blocked else "发现新版本" if newer else "版本信息" if client.can_connect() else "查看联机限制"
	badge.tooltip_text=client.status_text
	badge.accessibility_name=badge.text+" · "+client.status_text
	title.text="下载更新" if busy and client.progress>=0 else "更新已就绪" if ready else "联机需更新" if blocked else "发现新版本" if newer else "版本信息"
	status.text=client.status_text
	bar.visible=busy and client.progress>=0
	bar.value=maxi(0,client.progress)
	var note:="应用后请重新启动游戏，载入新资源。" if ready and kind=="pack" else "刷新后将载入新版本。" if ready and kind=="reload" else "应用更新并重新启动后生效。" if ready else "更新前仍可离线游玩。" if blocked else "本次更新可稍后安装。" if newer else ""
	if kind=="pack" and client.get("platform")=="android":
		note="素材在主菜单自动生效，无需安装。" if client.status_level!="error" else "已保留原有素材，可重试下载。"
		if busy:
			title.text="正在更新素材"
			badge.text="更新素材 %d%%"%client.progress if client.progress>=0 else "更新素材中"
		elif not newer and client.status_level=="gold":
			# A download finished during a match. The title screen's menu_ready
			# callback will activate it without stopping on an installer dialog.
			key=""
			title.text="正在应用素材"
			badge.text="正在应用素材"
		elif client.status_level=="ok" and not newer:
			title.text="素材已更新"
			badge.text="素材已更新"
	if not enabled:note="此版本未启用在线更新。"
	details.text=(note+"\n"+str(client.announcement)).strip_edges()
	primary.visible=enabled
	primary.disabled=busy
	if busy and primary.has_focus():later.grab_focus()
	primary.text="已下载 %d%%"%client.progress if busy and client.progress>=0 else "正在处理…" if busy else "应用更新" if ready else "下载更新" if newer else "重新检查"
	if busy and kind=="apk" and newer and client.progress<0:
		badge.text="正在处理更新"
		title.text="正在准备安装包"
	if not busy and ready and kind=="reload":primary.text="刷新游戏"
	if not busy and ready and kind=="apk":primary.text="安装更新"
	if not busy and kind=="pack" and newer and client.get("status_level")=="error":primary.text="重试素材更新"
	later.text="稍后" if busy or ready else "继续离线" if blocked else "暂不更新" if newer else "返回"
	if key.is_empty():
		if not busy:client.set_meta("prompt_seen","")
	elif not busy and client.get_meta("prompt_seen","")!=key:
		client.set_meta("prompt_seen",key)
		if not opened():open()
