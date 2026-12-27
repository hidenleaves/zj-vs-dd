extends Control

const Match=preload("res://scripts/combat/match_config.gd")
const Print = preload("res://scripts/presentation/manga.gd")
const MenuSounds = preload("res://scripts/presentation/menu_sounds.gd")

# Selection uses a still rendered by tools/review/venue_art.gd. The large
# audio/scene packs are only needed on entry into the actual arena.
class MapArt extends Sprite2D:
	var stage_index:=0

	func configure(index:int,picture:Texture2D):
		centered=false
		stage_index=index
		texture=picture
		texture_filter=TEXTURE_FILTER_NEAREST

const ROSTER_BUTTON = preload("res://scripts/select/select_roster_button.gd")
const HERO_CARD = preload("res://scripts/select/select_hero_card.gd")
const VS_MARK = preload("res://scripts/select/select_vs_mark.gd")
const ACTION_BUTTON = preload("res://scripts/select/select_action_button.gd")
const PLAYER_TAG = preload("res://scripts/select/select_player_tag.gd")
const TRANSITION = preload("res://scripts/select/select_transition.gd")

const PAPER := Print.PAPER
const CYAN := Print.CYAN
const CYAN_BRIGHT := Color("8ffff8")
const CORAL := Print.CORAL
const INK := Print.INK
const Roster = preload("res://scripts/characters/roster.gd")
static var NAMES := Roster.display_names()
const Editor = preload("res://scripts/select/selection_state.gd")
const Loader = preload("res://scripts/select/match_loader.gd")
const Commands = preload("res://scripts/select/selection_controls.gd")
const Chip = preload("res://scripts/select/draft_button.gd")
const Relay = Editor.Relay
const Stages = Editor.Stages
const CYCLE_ORDER := Roster.ORDER
const PLAYER_COLORS: Array[Color] = [CYAN, CORAL]
const HEADSHOT_ANCHORS := Roster.HEADSHOT_ANCHORS
const HERO_PORTRAIT_ASPECT := 250.0 / 130.0
const AVATAR_ASPECT := 55.0 / 27.0
const ROW_START := Vector2(84,172)
const ROW_GAP := 46.0
const WHEEL_ROW_WIDTH := 473.0
const WHEEL_STEP := 68.0
const WHEEL_CENTER_INDEX := 3 # Seven visible cells, additional fighters scroll in.
const WHEEL_VERTICAL_PADDING := 2.0

var HEADSHOTS:Array[Texture2D]
var state:=Editor.new()
var loader:=Loader.new()
var commands:=Commands.new()
var draft_buttons:=[]
var series_button:Button
var mode_button:Button
var _draft_key:=[]
var _last_pad:=false
var _message:=""
var _last_actor:=0
var stage_board:=preload("res://scripts/select/relay_stage.gd").new()
var _map_cache:={}
var team_mode:bool:
	get:return state.mode==Relay.TEAM
var squads:Array:
	get:return state.teams
var locks:Array:
	get:return state.locks
var edit_slot:Array:
	get:return state.edit_slot

var cards: Array[Button] = []
var portraits: Array[Array] = [[], []]
var hero_cards: Array[Control] = []
var vs_mark: Control
var fight_button: Button
var back_button: Button
var map_button: Button
var ballot_cards:=[]
var _sky: Node2D
var _map_backdrop: Node2D
var _roster_rows: Array[Control] = []
var _wheel_active: Array[int] = [-1, -1]
var _transition: Control
var _display_font: Font
var _body_font: Font
var _roster_theme: Theme
var _starting_fight: bool = false


func _setup_state() -> void:
	# GameInput.roster describes the previous battle, possibly a relay or
	# a tutorial. It must never provide the default picks for a new format.
	state.setup(GameInput.selection_book,[],GameInput.map_id,GameInput.solo,GameInput.training)
	var carry:Dictionary=GameInput.intermission
	GameInput.intermission={}
	if not carry.is_empty():state.resume_series(carry.config,carry.result)


func _seat() -> int:
	return -1


func _mine(i:int) -> bool:
	return i in [0,1] and (_seat()<0 or i==_seat())


func _can_change_rules() -> bool:
	return not state.training and not Match.Series.active(state.series) and state.phase==Editor.Phase.EDIT and not locks[0] and (not locks[1] or state.cpu[1])


func _can_map() -> bool:
	return state.phase==Editor.Phase.EDIT


func _can_lock(i:int) -> bool:
	return _mine(i) and not state.cpu[i] and not state.locked_members(i) and state.phase==Editor.Phase.EDIT and (not team_mode or Relay.valid(squads[i]))


func editable(i:int) -> bool:
	return _mine(i) and state.editable(i) and not state.locked_members(i)


func _draft_button(x:int,w:int,tint:Color,action:Callable) -> Button:
	var b:=Chip.new()
	b.build(Rect2(x,267,w,34),_display_font,tint,action)
	b.gui_input.connect(_pointer_focus.bind(b))
	add_child(b)
	return b


func _draft_init() -> void:
	for i in 2:
		var row:=[]
		var x:=8+i*355
		for j in Relay.TEAM:
			var b:=_draft_button(x+j*65,62,PLAYER_COLORS[i],_focus_member.bind(i,j))
			b.name="P%dMember%d"%[i+1,j+1]
			b.gui_input.connect(_slot_input.bind(i,j))
			row.append(b)
		var random:=_draft_button(x+195,32,PLAYER_COLORS[i],_shuffle_team.bind(i))
		random.name="P%dShuffle"%(i+1)
		random.tooltip_text="随机选择三名不同的角色"
		row.append(random)
		var lock:=_draft_button(x+230,38,PLAYER_COLORS[i],_confirm_slot.bind(i))
		lock.name="P%dConfirm"%(i+1)
		row.append(lock)
		draft_buttons.append(row)
	mode_button=_draft_button(281,77,Color("f4c67e"),_toggle_format)
	mode_button.name="MatchMode"
	mode_button.tooltip_text="切换单挑与三人接力，两个阵容独立保存"
	mode_button.visible=not state.training
	series_button=_draft_button(526,106,Print.GOLD,_cycle_length)
	series_button.name="Series"
	series_button.position.y=4
	series_button.size=Vector2(106,25)
	series_button.focus_mode=Control.FOCUS_NONE
	series_button.tooltip_text="轮换局制  ·  F4 / 手柄右摇杆按下"
	if not state.training:
		$ModeInfo.position.x=350
		$ModeInfo.size.x=168
		$SelectSubtitle.size.x=158
	_draw_draft()

func _cycle_length()->void:
	if not _can_change_rules():return
	var previous:=Match.Series.length_of(state.series)
	var next:int=Match.Series.LENGTHS[(Match.Series.LENGTHS.find(previous)+1)%3]
	if not _set_length(next):return
	MenuSounds.play(self,"turn")
	_changed()


func _set_length(length:int)->bool:
	return state.set_length(length)

func _draft_signature() -> Array:
	return [state.version,state.phase,commands.pad,_message,_seat(),state.preview.duplicate(),edit_slot.duplicate()]


func _draw_draft() -> void:
	if not mode_button:
		return
	var key:=_draft_signature()
	if key==_draft_key:
		return
	_draft_key=key
	var rules:=_can_change_rules()
	series_button.visible=not state.training
	series_button.show_slot(Match.Series.caption(state.series),"",false,false,not rules)
	var map_enabled:=_can_map()
	mode_button.show_slot("三人接力" if team_mode else "单挑","" if team_mode else _format_hint(),false,false,not rules)
	for i in 2:
		var can_edit:=editable(i)
		var slot_controls:Array=draft_buttons[i]
		for id in portraits[i].size():
			portraits[i][id].set_rank("",_seat()>=0)
		for j in slot_controls.size():
			var b=slot_controls[j]
			b.visible=team_mode
			if not team_mode: continue
			if j<Relay.TEAM:
				var active:bool=can_edit and j==edit_slot[i]
				if j>=squads[i].size():
					b.show_slot("","待选" if j==squads[i].size() else "空位",active,false,
							not can_edit or j>squads[i].size())
					b.tooltip_text=("点击角色头像入队" if can_edit else "等待选人")
				else:
					var id:int=squads[i][j]
					b.show_slot("",NAMES[id],active,locks[i],not can_edit,
						HEADSHOTS[id],_crop_region(HEADSHOTS[id],59.0/40.0,HEADSHOT_ANCHORS[id]),id)
					b.tooltip_text=NAMES[id]
					if can_edit:b.tooltip_text+="   点击编辑" if MobileDisplay.uses_touch() else "   左键编辑，右键撤下"
			elif j==Relay.TEAM:
				b.show_slot("随机","",false,false,not can_edit)
			else:
				var pending:bool=squads[i].size()<Relay.TEAM
				var label:="入队" if pending else "确认"
				if locks[i]: label="解锁" if _can_lock(i) else "已定"
				elif not _mine(i): label="待定"
				elif edit_slot[i]<squads[i].size() and selected(i)!=squads[i][edit_slot[i]]:
					label="换位" if squads[i].has(selected(i)) else "替换"
				b.show_slot(label,"",locks[i],locks[i],not can_edit if pending else not _can_lock(i))
				b.tooltip_text="取消本队确认" if locks[i] else "确认本队三人的出场顺序" if label=="确认" else label+" · "+NAMES[selected(i)]
		for button in [cards[i]]+portraits[i]:
			button.disabled=not can_edit
			button.focus_mode=Control.FOCUS_ALL if can_edit else Control.FOCUS_NONE
	map_button.disabled=not map_enabled
	map_button.focus_mode=Control.FOCUS_ALL if map_enabled else Control.FOCUS_NONE
	back_button.disabled=_starting_fight
	_update_action()
	_update_help()
	stage_board.sync()
	series_button.visible=not state.training and (not stage_board.showdown or not state.series.is_empty())
	if stage_board.showdown:series_button.position=Vector2(526,319 if not MobileDisplay.uses_touch() else 277)
	else:series_button.position=Vector2(526,4)
	_sync_local_touch()
	_sync_ballots()
	_last_pad=commands.pad


func _sync_ballots()->void:
	if ballot_cards.size()!=2:return
	var voting:=state.has_ballot()
	var seat:=_seat()
	var split:=state.ballot(0)!=state.ballot(1)
	for i in 2:
		var card=ballot_cards[i]
		card.visible=voting
		if not voting:continue
		var stage:=state.ballot(i)
		if not _map_cache.has(stage):_map_cache[stage]=Stages.picture(stage)
		card.position=Vector2(213+i*110,8 if stage_board.showdown else 322) if team_mode else Vector2(408+i*108,307)
		card.paint(i,seat,stage,_map_cache[stage],_mine(i) and _can_map(),split)
	if voting:
		map_button.hide()
	elif stage_board.showdown and not MobileDisplay.uses_touch():
		map_button.show()
		map_button.position=Vector2(216,8)


func _format_hint() -> String:
	if MobileDisplay.uses_touch():return "点按切换"
	return "返回键 切换" if commands.pad else "Tab 切换"


func _action_title(text:String,enabled:bool) -> void:
	fight_button.visible=not text.is_empty()
	fight_button.disabled=not enabled
	fight_button.focus_mode=Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	fight_button.title_label.add_theme_font_size_override("font_size",16 if text.length()>8 else 20)
	fight_button.title_label.text=text
	fight_button.accessibility_name=text
	fight_button.queue_redraw()


func lineup_ready() -> bool:
	return locks==[true,true] and not state.config().is_empty()


func _update_action() -> void:
	var enabled:=state.can_start() and not _starting_fight
	var text:="开始训练" if state.training else "开始对决"
	if _starting_fight:
		text="载入对局…"
	elif team_mode and (not Relay.valid(squads[0]) or not Relay.valid(squads[1])):
		text=""
	elif not enabled:
		text="等待双方确认" if not locks.has(true) else "等待青队确认" if not locks[0] else "等待赤队确认"
	_action_title(text,enabled)


func _update_help() -> void:
	var note:="点击入队　右键撤下" if team_mode and (squads[0].size()<3 or squads[1].size()<3) else "选中队友可交换顺位" if team_mode else "自由选择双方角色"
	if team_mode:note=""
	if state.training: note="上排选角色，下排选陪练"
	elif Match.Series.active(state.series):
		note="平局 · 双方保留成员" if state.series[4]<0 else "P%d 保留成员　P%d 可换人"%[state.series[4]+1,2-state.series[4]]
	$SelectSubtitle.text=note if _message.is_empty() else _message
	var lines:String
	if commands.pad:
		lines="左右预览  上下顺位  A 入队\nX 随机   Y 换位   B 取消\n肩键换图   开始键 开战" if team_mode else "左右选人   上下换队\n肩键换图   开始键 开战"
	elif team_mode:
		lines="A D 预览   W S 顺位   J 入队\n← → 预览   ↑ ↓ 顺位  逗号入队\n满员锁定　回车开战"
		if state.cpu[1]:
			lines="A D 预览   W S 顺位   J 入队\nL 随机   U 交换   K 取消\n满员锁定　回车开战"
	else:
		lines="A D 选青队   ← → 选赤队\nM 换图   回车 开始"
	if MobileDisplay.uses_touch():lines="点头像选人\n点地图切换场地"
	if not team_mode and state.has_ballot():
		lines="点地图投票" if MobileDisplay.uses_touch() else "肩键投图   开始键开战" if commands.pad else "青队 M  赤队 ]   投图"
		lines+="\n"+("异图各半　回车开战" if state.ballot(0)!=state.ballot(1) else "同图直入　回车开战")
		if MobileDisplay.uses_touch() or commands.pad:lines=lines.replace("　回车开战","")
	$SelectionKeys.text=lines


func _changed(side:=-1,flash:=true) -> void:
	_message=""
	loader.invalidate()
	for i in 2:
		if _wheel_active[i]!=selected(i):
			refresh(i,true,flash)
	_draw_draft()
	_update_focus(side)


func _toggle_format() -> void:
	if _can_change_rules() and state.set_mode(Relay.SINGLE if team_mode else Relay.TEAM):
		_pad_side=[0,1]
		MenuSounds.play(self,"turn")
		_changed()


func _focus_member(i:int,j:int) -> void:
	if not editable(i) or not team_mode:
		return
	if state.focus(i,j) or (stage_board.blank[i] and j==edit_slot[i] and j<squads[i].size()):
		stage_board.reveal(i)
		MenuSounds.play(self,"tick")
		refresh(i,true,false)
		_draw_draft()
	_update_focus(i)


func _slot_input(event:InputEvent,i:int,j:int) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		if editable(i) and state.remove(i,j):
			_after_pick(i)
			get_viewport().set_input_as_handled()


func _confirm_slot(i:int) -> void:
	if not team_mode or not _mine(i):return
	if stage_board.blank[i] and editable(i) and squads[i].size()<Relay.TEAM:
		for step in range(1,Roster.COUNT+1):
			var candidate:=Roster.next(selected(i),step)
			if not squads[i].has(candidate):
				_browse(i,candidate)
				return
	if locks[i]:
		_lock_team(i)
	elif editable(i):
		var j:int=edit_slot[i]
		if j==squads[i].size() or selected(i)!=squads[i][j]:
			pick(i,selected(i))
		elif squads[i].size()<Relay.TEAM:
			_focus_member(i,squads[i].size())
		else:
			_lock_team(i)


func _shuffle_team(i:int) -> void:
	if editable(i) and state.shuffle(i):
		_after_pick(i)


func _lock_team(i:int) -> void:
	if _can_lock(i) and state.lock(i,not locks[i]):
		if locks[i]:
			MenuSounds.selection(self,"lock")
			hero_cards[i].play_lock_flash()
		else:
			state.remove(i,Relay.TEAM-1)
			MenuSounds.play(self,"back")
		_changed(i,false)


func _after_pick(i:int) -> void:
	if team_mode and Relay.valid(squads[i]):state.lock(i,true)
	if not team_mode:MenuSounds.selection(self,Roster.IDS[selected(i)],i)
	_changed(i)

var _touch_actions:Array[Button]=[]
var _restore_android_back:=false
var _old_android_back:=true

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and _restore_android_back and is_inside_tree() and not _starting_fight:
		_return_from_board()


func _exit_tree() -> void:
	if _restore_android_back:get_tree().quit_on_go_back=_old_android_back


func _add_touch_action(title:String,x:int,action:Callable) -> void:
	var b:=_button(Rect2(x,301,94,33),title,action)
	b.text=title
	b.focus_mode=Control.FOCUS_NONE
	Print.button(b,Print.NAVY,Print.GOLD,13)
	_touch_actions.append(b)


func _sync_local_touch() -> void:
	if _touch_actions.is_empty():return
	var complete:bool=stage_board.showdown
	_touch_actions[0].visible=team_mode and not complete and editable(0) and not squads[0].is_empty()
	for j in [1,2]:
		_touch_actions[j].visible=complete
	if complete:
		map_button.visible=true
		map_button.position=Vector2(414,298)
	elif team_mode:
		map_button.position=Vector2(216,323)


func _touch_remove() -> void:
	if team_mode and editable(0) and state.remove(0,squads[0].size()-1):
		MenuSounds.play(self,"back")
		_after_pick(0)


func _ready() -> void:
	_setup_state()
	if MobileDisplay.uses_touch() and _seat()<0:
		_restore_android_back=true
		_old_android_back=get_tree().quit_on_go_back
		get_tree().quit_on_go_back=false
	if state.training:loader=Loader.new(false)
	HEADSHOTS=Roster.portraits()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_display_font = Print.face(840)
	_body_font = Print.face(670)
	_roster_theme = _build_theme()
	theme = _roster_theme
	_build_background()
	stage_board.attach(self)
	add_child(stage_board)
	_build_header()
	_build_roster()
	_build_actions()
	if _restore_android_back and state.cpu[1] and not state.training:
		_add_touch_action("撤下末位",80,_touch_remove)
		_touch_actions[0].position.y=324
		_add_touch_action("轮换顺序",14,_operate.bind(Commands.Op.NEXT,0))
		_add_touch_action("交换后排",118,_operate.bind(Commands.Op.SWAP,0))
	_draft_init()
	_build_transition()
	_wire_focus()
	for i in 2:
		refresh(i, false, false)
	_refresh_map_preview(false)
	MenuSounds.selection(self, "open")
	_focus_ready.call_deferred()
	print("SELECT_READY fighters=%d maps=%d" % [NAMES.size(), Stages.MAP_NAMES.size()])


func _focus_ready() -> void:
	if is_inside_tree():
		_update_focus(_seat())


func _build_theme() -> Theme:
	var interface_theme := Theme.new()
	interface_theme.default_font = _body_font
	interface_theme.default_font_size = 10
	interface_theme.set_color(&"font_color", &"Label", Color("f4f8ff"))
	interface_theme.set_font(&"font", &"Label", _body_font)
	interface_theme.set_color(&"font_color", &"Button", Color("f4f8ff"))
	interface_theme.set_font(&"font", &"Button", _body_font)
	return interface_theme


func _build_background() -> void:
	_sky = MapArt.new()
	_map_cache[0]=Stages.picture(0)
	_sky.configure(-1,_map_cache[0])
	_sky.name = "RooftopBackdrop"
	_sky.z_index = -3
	_sky.modulate = Color(0.62, 0.67, 0.80, 1.0)
	add_child(_sky)
	_map_backdrop = MapArt.new()
	_map_backdrop.name = "SelectedMapBackdrop"
	_map_backdrop.z_index = -3
	_map_backdrop.modulate = Color(0.66, 0.70, 0.82, 1.0)
	_map_backdrop.visible = false
	add_child(_map_backdrop)
	if MobileDisplay.uses_touch():
		_sky.add_to_group("wing_source")
		_map_backdrop.add_to_group("wing_source")

	var grade := ColorRect.new()
	grade.name = "BackdropColorGrade"
	grade.color = Color(0.018, 0.032, 0.085, 0.40)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade.z_index = -2
	add_child(grade)
	grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.015, 0.03, 0.085, 0.08),
		Color(0.015, 0.03, 0.08, 0.42),
		Color(0.012, 0.024, 0.065, 0.94),
	])
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.width = 4
	gradient_texture.height = 64
	gradient_texture.fill_from = Vector2(0, 0)
	gradient_texture.fill_to = Vector2(0, 1)
	var shade := TextureRect.new()
	shade.name = "BottomReadabilityShade"
	shade.texture = gradient_texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.z_index = -1
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_header() -> void:
	back_button = ACTION_BUTTON.new()
	back_button.call("configure", "back", CYAN, _display_font, _body_font)
	back_button.position = Vector2(16, 5)
	back_button.pressed.connect(_return_from_board)
	back_button.gui_input.connect(_pointer_focus.bind(back_button))
	add_child(back_button)

	var title := _label("训练选角" if GameInput.training else "角色选择", 21, _display_font, Color("f8fbff"))
	title.name = "SelectTitle"
	title.position = Vector2(96, 2)
	title.size = Vector2(94, 29)
	title.add_theme_color_override(&"font_outline_color", Color(0.025, 0.05, 0.11, 0.92))
	title.add_theme_constant_override(&"outline_size", 2)
	add_child(title)

	var subtitle := _label("",10,_display_font,CYAN_BRIGHT)
	subtitle.name = "SelectSubtitle"
	subtitle.position = Vector2(192,10)
	subtitle.size = Vector2(228,16)
	subtitle.clip_text=true
	add_child(subtitle)
	var mode_text := "训练模式    /    自选陪练" if GameInput.training else "单人模式    /    "+GameInput.ai_level_name()+" 电脑" if GameInput.solo else "双人模式    /    本地同屏"
	var mode := _label(mode_text,11,_display_font,Print.PAPER)
	mode.name="ModeInfo"
	mode.position=Vector2(394,4)
	mode.size=Vector2(222,25)
	mode.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	mode.add_theme_color_override("font_outline_color",Color("0b1428"))
	mode.add_theme_constant_override("outline_size",3)
	add_child(mode)


func _build_roster() -> void:
	vs_mark = VS_MARK.new()
	vs_mark.call("configure", _display_font)
	add_child(vs_mark)

	for i in 2:
		var hero: Control = HERO_CARD.new()
		hero.call("configure", i, _display_font)
		add_child(hero)
		hero_cards.append(hero)
		var card := _button(
			Rect2(hero.position, hero.size),
			"切换%s角色" % ("P1" if i == 0 else ("陪练" if GameInput.training else "电脑" if GameInput.solo else "P2")),
			pick_next.bind(i),
			"HeroCardButtonP%d" % [i + 1]
		)
		cards.append(card)

		var tag: Control = PLAYER_TAG.new()
		tag.call("configure", i, _display_font)
		add_child(tag)

		var row := Control.new()
		row.name = "RosterRowP%d" % [i + 1]
		row.position = ROW_START + Vector2(0, ROW_GAP * float(i) - WHEEL_VERTICAL_PADDING)
		row.size = Vector2(WHEEL_ROW_WIDTH, 46)
		row.clip_contents = true
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		_roster_rows.append(row)

		for id in NAMES.size():
			var slot := ROSTER_BUTTON.new()
			slot.call(
				"configure",
				i,
				id,
				NAMES[id],
				HEADSHOTS[id],
				_crop_region(HEADSHOTS[id], AVATAR_ASPECT, HEADSHOT_ANCHORS[id]),
				PLAYER_COLORS[i],
				_display_font
			)
			slot.pressed.connect(pick.bind(i, id))
			slot.gui_input.connect(_pointer_focus.bind(slot))
			row.add_child(slot)
			portraits[i].append(slot)



func _build_actions() -> void:
	fight_button = ACTION_BUTTON.new()
	fight_button.call("configure", "fight", CORAL, _display_font, _body_font)
	fight_button.position = Vector2(168, 307)
	fight_button.pressed.connect(fight)
	fight_button.gui_input.connect(_pointer_focus.bind(fight_button))
	add_child(fight_button)

	map_button = ACTION_BUTTON.new()
	map_button.call("configure", "map", CYAN, _display_font, _body_font)
	map_button.position = Vector2(408, 307)
	map_button.pressed.connect(cycle_map)
	map_button.gui_input.connect(_pointer_focus.bind(map_button))
	add_child(map_button)
	for i in 2:
		var card=preload("res://scripts/select/stage_ballot.gd").new()
		card.name="StageBallot%d"%(i+1)
		card.size=Vector2(103,38)
		card.pressed.connect(_change_stage.bind(1,i))
		ballot_cards.append(card)
		add_child(card)
	var legend := _label("",11 if MobileDisplay.uses_touch() else 9,_display_font,Color("def7ff"))
	legend.name="SelectionKeys"
	legend.position=Vector2(13,305)
	legend.size=Vector2(149,48)
	legend.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	legend.add_theme_color_override("font_outline_color",Color("081422"))
	legend.add_theme_constant_override("outline_size",3)
	add_child(legend)


func _build_transition() -> void:
	_transition = TRANSITION.new()
	_transition.call("configure")
	add_child(_transition)
	_transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _label(text: String, font_size: int, font: Font, color: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_font_override(&"font", font)
	result.add_theme_font_size_override(&"font_size", font_size)
	result.add_theme_color_override(&"font_color", color)
	result.add_theme_color_override(&"font_shadow_color", Color(0.01, 0.025, 0.06, 0.86))
	result.add_theme_constant_override(&"shadow_offset_x", 1)
	result.add_theme_constant_override(&"shadow_offset_y", 1)
	return result


func _button(rect: Rect2, title: String, action: Callable, node_name: String = "") -> Button:
	var button := Button.new()
	if not node_name.is_empty():
		button.name = node_name
	add_child(button)
	button.position = rect.position
	button.size = rect.size
	button.accessibility_name = title
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for key: StringName in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed", &"disabled"]:
		button.add_theme_stylebox_override(key, StyleBoxEmpty.new())
	button.pressed.connect(action)
	button.gui_input.connect(_pointer_focus.bind(button))
	return button


func _pointer_focus(event:InputEvent,button:Button) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		if commands.pad:
			commands.pad=false
			_draw_draft()
		if button!=back_button and button!=fight_button:
			_update_focus.call_deferred()


func selected(i:int) -> int:
	return state.preview[i]


func pick(i:int,id:int) -> void:
	if not editable(i):return
	if state.choose(i,id):
		_after_pick(i)
	elif team_mode and edit_slot[i]==squads[i].size() and squads[i].has(id):
		_message="已入队"
		_draw_draft()
	elif team_mode and squads[i].find(id)==edit_slot[i] and selected(i)!=id:
		_browse(i,id)


func _browse(i:int,id:int) -> void:
	if not editable(i):return
	if not team_mode:
		pick(i,id)
	elif state.browse(i,id):
		stage_board.reveal(i)
		_message=""
		MenuSounds.play(self,"tick")
		refresh(i,true,false)
		_draw_draft()
		_update_focus(i)


func pick_next(i:int) -> void:
	if i in [0,1]:
		_browse(i,Roster.next(selected(i),1))


func cycle(i:int) -> void:
	pick_next(i)


func refresh(i: int, animate: bool = true, flash: bool = false) -> void:
	if i < 0 or i >= 2 or hero_cards.size() != 2:
		return
	var id := selected(i)
	var hero: Control = hero_cards[i]
	var art:=HEADSHOTS[id]
	var anchor:Vector2=HEADSHOT_ANCHORS[id]
	if Roster.IDS[id]=="moqianji":
		art=load("res://assets/ui/select_fx/cards/moqianji.webp")
		anchor=Vector2(.54,.012)
	elif Roster.IDS[id]=="shenbaiye":
		art=load("res://assets/characters/shenbaiye/portrait.webp")
		anchor=Vector2(.747,.318)
	hero.call(
		"set_character",
		id,
		NAMES[id],
		art,
		_crop_region(art, HERO_PORTRAIT_ASPECT, anchor),
		animate
	)
	for k in NAMES.size():
		var slot: Button = portraits[i][k]
		slot.call("set_active", k == id, animate)
	_update_wheel(i, id, animate)
	if flash:
		var active_slot: Button = portraits[i][id]
		active_slot.call("play_flash")
		hero.call("play_lock_flash")
	if cards.size() == 2:
		var card: Button = cards[i]
		card.focus_neighbor_bottom = portraits[i][id].get_path()


var _wheel_cursor:=[0.0,0.0]
var _scroll:=[null,null]


func _update_wheel(side:int,active_id:int,animate:bool) -> void:
	if _scroll[side]!=null and _scroll[side].is_valid():
		_scroll[side].kill()
	var target:float=CYCLE_ORDER.find(active_id)
	if not animate or _wheel_active[side]<0:
		_position_wheel(target,side)
	else:
		var start:float=_wheel_cursor[side]
		var half:=Roster.COUNT*.5
		var diff:=fposmod(target-start+half,Roster.COUNT)-half
		# Continue from the rendered positions, even after repeated input.
		var slide:=create_tween()
		_scroll[side]=slide
		slide.tween_method(_position_wheel.bind(side),start,start+diff,.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		slide.tween_callback(_position_wheel.bind(target,side))
	_wheel_active[side]=active_id


func _position_wheel(cursor:float,side:int) -> void:
	_wheel_cursor[side]=cursor
	var half:=Roster.COUNT*.5
	for n in Roster.COUNT:
		var b:Button=portraits[side][CYCLE_ORDER[n]]
		var offset:=fposmod(n-cursor+half,Roster.COUNT)-half
		b.visible=absf(offset)<4.5
		b.position=Vector2((WHEEL_CENTER_INDEX+offset)*WHEEL_STEP,WHEEL_VERTICAL_PADDING)
		b.modulate.a=clampf((half-absf(offset))*2.,0.,1.)


func _crop_region(texture: Texture2D, target_ratio: float, anchor: Vector2) -> Rect2:
	var source := texture.get_size()
	var source_ratio := source.x / source.y
	var region := Rect2(Vector2.ZERO, source)
	if source_ratio > target_ratio:
		region.size.x = source.y * target_ratio
		region.position.x = (source.x - region.size.x) * anchor.x
	else:
		region.size.y = source.x / target_ratio
		region.position.y = (source.y - region.size.y) * anchor.y
	return region


func cycle_map() -> void:
	_change_stage(1)


func _change_stage(direction:int,side:=0) -> void:
	if not _can_map():return
	var stage:=posmod(state.ballot(side)+direction,Stages.MAP_NAMES.size())
	if state.has_ballot():
		if not state.vote_map(side,stage):return
	else:
		if not state.set_map(stage):return
		if team_mode:
			for i in 2:
				if Relay.valid(squads[i]):state.lock(i,true)
	MenuSounds.play(self,"turn")
	_refresh_map_preview(true)
	_changed()


func selection_map() -> int:
	return state.map_id


func _refresh_map_preview(animate:bool) -> void:
	var map_id:=selection_map()
	var custom := map_id > 0
	_sky.visible = not custom
	_map_backdrop.visible = custom
	if not _map_cache.has(map_id):
		_map_cache[map_id]=Stages.picture(map_id)
	var picture:Texture2D=_map_cache[map_id]
	if custom:
		_map_backdrop.call("configure", map_id - 1, picture)
	map_button.call("set_map", GameInput.map_name(map_id), picture, animate)


func _wire_focus() -> void:
	for i in 2:
		for id in Roster.COUNT:
			var button:Button=portraits[i][id]
			button.focus_neighbor_left=portraits[i][Roster.next(id,-1)].get_path()
			button.focus_neighbor_right=portraits[i][Roster.next(id,1)].get_path()
			button.focus_neighbor_top=cards[i].get_path()
			button.focus_neighbor_bottom=draft_buttons[i][edit_slot[i]].get_path() if team_mode else fight_button.get_path() if state.has_ballot() else map_button.get_path()


func _update_focus(side:=-1) -> void:
	if not is_inside_tree() or _starting_fight:
		return
	if side in [0,1]:
		_last_actor=side
	_wire_focus()
	if not fight_button.disabled and stage_board.showdown:
		fight_button.grab_focus()
		return
	for i in [_last_actor,1-_last_actor]:
		if editable(i):
			if team_mode:
				draft_buttons[i][edit_slot[i]].grab_focus()
			else:
				portraits[i][selected(i)].grab_focus()
			return
	if not fight_button.disabled:
		fight_button.grab_focus()
	else:
		back_button.grab_focus()


func fight() -> void:
	if _starting_fight or not state.can_start():
		return
	var config:=state.begin()
	if config.is_empty():
		return
	_starting_fight=true
	_refresh_map_preview(false)
	var tree:=get_tree()
	# Always paint the actual starters in the final face-off.
	for i in 2:
		refresh(i,false,true)
	_draw_draft()
	await tree.process_frame
	if not is_inside_tree():
		return
	if not await loader.prepare(tree,config) or not is_inside_tree():
		_recover_start("资源载入失败，请重试")
		return
	state.phase=Editor.Phase.START
	MenuSounds.selection(self,"lock")
	_transition.visible=true
	_transition.mouse_filter=Control.MOUSE_FILTER_STOP
	_transition.progress=0.0
	var sweep:=create_tween()
	sweep.tween_property(_transition,"progress",1.0,.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await sweep.finished
	if not is_inside_tree():
		return
	if not loader.ready_for(state.config()) or loader.start(tree,config,false)!=OK:
		_recover_start("切换场景失败，请重试")


func _recover_start(reason:String) -> void:
	if not is_inside_tree(): return
	loader.invalidate()
	_starting_fight=false
	_transition.visible=false
	_transition.progress=0.0
	_transition.mouse_filter=Control.MOUSE_FILTER_IGNORE
	state.resume_edit()
	_message=reason
	_draw_draft()
	_update_focus()


func _return_from_board() -> void:
	if stage_board.showdown and _seat()<0:
		_cancel(_last_actor,true)
	else:
		back()


func back() -> void:
	if _starting_fight:
		return
	MenuSounds.play(self,"back")
	if get_tree().change_scene_to_file("res://scenes/main_menu.tscn")!=OK:
		_message="返回失败，请重试"
		_draw_draft()


func _cancel(side:int,leave:bool) -> void:
	if _can_lock(side) and locks[side]:
		_lock_team(side)
	elif leave:
		for i in 2:
			if _can_lock(i) and locks[i]:
				_lock_team(i)
				return
		back()
	elif editable(side) and team_mode and state.remove(side):
		_after_pick(side)


func shift_lineup(side:int,shift:int) -> void:
	if not stage_board.showdown or _starting_fight or _seat()>=0:return
	var changed_order:=state.swap_reserves(side) if shift==0 else state.rotate_lineup(side,shift)
	if changed_order:
		stage_board.slide(side,shift)
		MenuSounds.play(self,"turn")
		_changed(side,false)


func _operate(op:int,side:int) -> void:
	if stage_board.showdown and op in [Commands.Op.PREVIOUS,Commands.Op.NEXT,Commands.Op.ABOVE,Commands.Op.BELOW,Commands.Op.SWAP]:
		if _seat()>=0:side=_seat()
		elif state.cpu[1]:side=0
		var shift:=0
		if op in [Commands.Op.PREVIOUS,Commands.Op.NEXT]:
			var direction:=1 if op==Commands.Op.NEXT else -1
			shift=direction if side==1 else -direction
		shift_lineup(side,shift)
		return
	match op:
		Commands.Op.PREVIOUS,Commands.Op.NEXT:
			var direction:=1 if op==Commands.Op.NEXT else -1
			_browse(side,Roster.next(selected(side),direction))
		Commands.Op.ABOVE,Commands.Op.BELOW:
			if team_mode:
				_focus_member(side,posmod(edit_slot[side]+(1 if op==Commands.Op.BELOW else -1),state.next_slot(side)+1))
			elif commands.pad and _seat()<0:
				_pad_side[side]=1-_pad_side[side]
				_update_focus(_pad_side[side])
		Commands.Op.RANDOM:
			_shuffle_team(side)
		Commands.Op.SWAP:
			if team_mode and editable(side) and squads[side].size()>1 and edit_slot[side]<squads[side].size():
				pick(side,squads[side][(edit_slot[side]+1)%squads[side].size()])
		Commands.Op.MAP_NEXT,Commands.Op.MAP_PREV:
			_change_stage(1 if op==Commands.Op.MAP_NEXT else -1,side)
		Commands.Op.FORMAT:
			_toggle_format()
		Commands.Op.PICK_CURRENT:
			if stage_board.showdown:
				if not fight_button.disabled:
					fight()
				return
			var actor:=_seat() if _seat()>=0 else 0 if state.cpu[1] else _last_actor
			if team_mode and editable(actor):
				_confirm_slot(actor)
			elif not team_mode:
				fight()
		Commands.Op.CONFIRM:
			if team_mode and not locks[side]:
				_confirm_slot(side)
			elif not team_mode or not fight_button.disabled:
				fight()
		Commands.Op.CANCEL:
			_cancel(side,commands.pad and (not team_mode or squads[side].is_empty()))
		Commands.Op.START:
			fight()
		Commands.Op.BACK:
			_cancel(_last_actor,true)


var _pad_side:=[0,1]


func _input(event:InputEvent) -> void:
	if _starting_fight:
		get_viewport().set_input_as_handled()
		return
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F4) or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_RIGHT_STICK):
		get_viewport().set_input_as_handled()
		_cycle_length()
		return
	if stage_board.pointer(event):
		get_viewport().set_input_as_handled()
		return
	var op:=commands.command(event,GameInput,_seat())
	if op==Commands.Op.NONE:
		# Prevent implicit GUI activation from key repeat or stick noise.
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if commands.pad!=_last_pad:
		_draw_draft()
	var side:=commands.owner
	if not team_mode and commands.pad and _seat()<0 and op not in [Commands.Op.ABOVE,Commands.Op.BELOW,Commands.Op.MAP_PREV,Commands.Op.MAP_NEXT]:
		side=_pad_side[side]
	_operate(op,side)
