extends "res://scripts/select.gd"
## Shared editor and controls. The preview may run ahead of the network, but
## only an authoritative, exact match ticket can be used for a ready vote.
const Protocol = preload("res://scripts/net/protocol.gd")
var lobby
var net
var preparing:=false
var _seen:=[]
var _advertised:=[]
var _warm_at:=0
var _status_at:=0
var _undo_pick:Button


func _setup_state() -> void:
	net.draft.copy_view(state,net.seat)


func _seat() -> int:
	return net.seat


func _ready() -> void:
	super()
	$SelectTitle.text="联网选角"
	if MobileDisplay.uses_touch():
		_undo_pick=_button(Rect2(74,324,104,32),"撤下末位",_undo_last,"UndoPick")
		_undo_pick.text="撤下末位"
		_undo_pick.focus_mode=Control.FOCUS_NONE
		Print.button(_undo_pick,Print.NAVY,Print.GOLD,13)
		_sync_touch_actions()
	for i in 2:
		var side:="P%d"%(i+1)
		cards[i].accessibility_name=side+" 切换角色"
		for id in Roster.COUNT:
			var b=portraits[i][id]
			b.accessibility_name=side+" · "+NAMES[id]
	sync_room()


func _undo_last() -> void:
	if team_mode and editable(net.seat) and not net.draft.waiting():
		if state.remove(net.seat,squads[net.seat].size()-1):
			_after_pick(net.seat)


func _sync_touch_actions() -> void:
	if not _undo_pick:return
	_undo_pick.visible=team_mode and not state.locked_members(net.seat) and editable(net.seat) and not squads[net.seat].is_empty()
	_undo_pick.disabled=net.draft.waiting()
	if team_mode:
		var complete:=lineup_ready()
		_undo_pick.position=Vector2(115,301) if complete else Vector2(74,324)
		# Touch players need access to both choices even on the final lineup.
		map_button.visible=not state.has_ballot()
		map_button.position=Vector2(414,298) if complete else Vector2(216,323)
		mode_button.visible=not complete or net.seat==0
		mode_button.position=Vector2(13,305) if complete else Vector2(275,36)


func _draw_draft() -> void:
	super()
	_sync_touch_actions()


func _process(_delta:float) -> void:
	var now:=Time.get_ticks_msec()
	if _warm_at and now>=_warm_at:
		_warm_at=0
		if net.phase==net.ROOM and not net.draft.waiting() and lobby.packs!=null:
			var plan:=state.config()
			if not plan.is_empty() and net.draft.matches_preview(net.seat,plan.ticket):
				lobby.packs.warm_lineup(plan,not state.has_ballot())
	if now>=_status_at:
		_status_at=now+500
		_connection_info()


func _connection_info() -> void:
	var code_text:="直连" if net==NetDuel else "房间 "+Protocol.code_text(net.code)
	var details:="%s  ·  %s"%[code_text,net.connection_text()]
	if team_mode and net.draft.hidden() and _connected():details+="  ·  对方顺序待揭晓"
	if net==NetRoom and NetRoom.cpu[1]:
		details+="  ·  人机 "+GameInput.ai_level_name(NetRoom.ai_level)
	var text:=details if _message.is_empty() else _message
	if $SelectSubtitle.text!=text:
		$SelectSubtitle.text=text


func _set_length(length:int)->bool:
	return net.choose_length(length)

func _can_change_rules() -> bool:
	return not Match.Series.active(state.series) and editable(0) and not net.draft.waiting()


func _can_map() -> bool:
	return net.seat in [0,1] and (net.seat==0 or state.has_ballot()) and not preparing and net.phase==net.ROOM and not locks[net.seat] and not net.draft.waiting()


func _can_lock(i:int) -> bool:
	return i==net.seat and i in [0,1] and net.phase==net.ROOM and not preparing and not net.draft.waiting() and _connected() and not state.config().is_empty()


func _connected() -> bool:
	return net==NetDuel or (NetRoom.online==[true,true] and NetRoom.occupied==[true,true])


func _reserved() -> bool:
	return net==NetRoom and net.seat in [0,1] and NetRoom.occupied[1-net.seat] and not NetRoom.online[1-net.seat]


func _format_hint() -> String:
	return "房主设置" if net.seat!=0 else super()


func editable(i:int) -> bool:
	if i not in [0,1] or i!=net.seat or preparing or net.phase!=net.ROOM or locks[i]:
		return false
	if not team_mode and state.locked_members(i):return false
	var ch=net.draft
	return not ch.needs_sync and not ch.outgoing.has(ch.Action.LENGTH) and not ch.outgoing.has(ch.Action.VOTE) and not ch.outgoing.has(ch.Action.MODE)


func _after_pick(i:int) -> void:
	var sent:bool=net.choose_team(squads[i]) if team_mode else net.choose(Roster.network_id(selected(i)),false)
	if sent:
		_message=""
		if not team_mode:MenuSounds.selection(self,Roster.IDS[selected(i)],i)
	_seen.clear()
	sync_room()
	_update_focus(i)


func selection_map()->int:
	return state.ballot(net.seat)


func _change_stage(direction:int,side:=-1) -> void:
	if not _can_map() or (side>=0 and side!=net.seat): return
	var stage:=posmod(selection_map()+direction,Stages.MAP_NAMES.size())
	var sent:bool=net.vote_map(stage) if state.has_ballot() else net.choose_map(stage)
	if sent:
		net.assets.invalidate()
		_message=""
		MenuSounds.play(self,"turn")
		sync_room()


func _toggle_format() -> void:
	if _can_change_rules() and net.choose_mode(Relay.SINGLE if team_mode else Relay.TEAM):
		_message=""
		MenuSounds.play(self,"turn")
		sync_room()


func _lock_team(i:int) -> void:
	if _can_lock(i):
		fight()


func fight() -> void:
	if not _connected():return
	if net.phase==net.OVER:
		net.rematch()
		return
	if not _can_lock(net.seat): return
	var config:=state.config()
	if config.is_empty() or not net.draft.matches_preview(net.seat,config.ticket):
		_message="阵容不同步，正在重新确认"
		net.resync()
		sync_room()
		return
	var own:int=net.seat
	if locks[own]:
		if net.choose(config.codes[own],false):
			MenuSounds.play(self,"back")
		sync_room()
		return
	preparing=true
	_message=""
	state.phase=Editor.Phase.PREPARE
	sync_room()
	# Player readiness is not a LOAD receipt. A split ballot can still
	# change the stage. Fetch only the common and fighter packs in advance.
	# _load_round preloads and verifies the sealed plan on both peers.
	var voting:=state.has_ballot()
	var ok:=true
	if not voting:
		ok=await net.assets.prepare(get_tree(),config)
	elif lobby.packs!=null:
		ok=await lobby.packs.ready_lineup(config,true,false)
	if not is_inside_tree(): return
	preparing=false
	state.phase=Editor.Phase.EDIT
	if net.seat!=own or net.phase!=net.ROOM or not _connected() or not net.draft.matches_preview(net.seat,config.ticket):
		_message="阵容已更新，请重新确认"
	elif not ok or (not voting and not net.assets.ready_for(config)):
		_message="资源加载失败，请重试"
	elif net.choose(config.codes[own],true):
		MenuSounds.selection(self,"lock")
		hero_cards[own].play_lock_flash()
	_seen.clear()
	sync_room()


func back() -> void:
	if preparing:
		net.assets.invalidate()
	lobby._back()


func _draft_signature() -> Array:
	return super()+[net.draft.state.session,net.draft.state.version,net.seat,net.draft.sequence,net.draft.waiting(),net.phase,preparing,_connected(),_reserved()]


func lineup_ready() -> bool:
	var config:=state.config()
	# Keep the cards visible while an order edit or vote is in flight.
	# fight() still requires acknowledgement of the exact ticket.
	return not config.is_empty() and not net.draft.needs_sync and not net.draft.state.config().is_empty()


func shift_lineup(side:int,shift:int) -> void:
	if not stage_board.showdown or _starting_fight:return
	if side!=net.seat or not editable(side) or not _connected() or votes_locked():return
	var row:=state.ordered_team(side,shift)
	if row.is_empty() or not net.choose_team(row):return
	net.assets.invalidate()
	_message=""
	sync_room()
	stage_board.slide(side,shift)
	MenuSounds.play(self,"turn")


func _update_action() -> void:
	var can:=_can_lock(net.seat)
	var text:="确认准备"
	if _reserved():
		text="对手离线 · 保留席位 30 秒"
	elif not _connected():
		text="等待加入"
	elif net.phase==net.OVER:
		text="申请再战"
		can=net.seat in [0,1] and not votes_locked() and _connected()
	elif net.phase==net.LOADING:
		text="对阵确认"
	elif preparing:
		text="载入双方阵容…"
	elif net.draft.waiting():
		text="同步阵容…"
	elif team_mode and net.seat in [0,1] and squads[net.seat].size()<Relay.TEAM:
		text="我方已选 %d / 3"%squads[net.seat].size()
	elif team_mode and state.config().is_empty():
		text="等待对方选人"
	elif votes_locked():
		text="取消准备"
	_action_title(text,can)
	if _reserved():fight_button.title_label.add_theme_font_size_override("font_size",13)
	map_button.title_label.text="预选地图  ▶" if net.seat==0 else "满员后投图"


func votes_locked() -> bool:
	return net.seat in [0,1] and net.votes[net.seat]


func _update_help() -> void:
	_connection_info()
	var keys:="A D 预览  J 入队  K 撤下\nW S 顺位   U 交换   回车准备" if team_mode else "A D 选人   回车准备"
	if commands.pad:
		keys="左右预览  上下顺位  A 入队\nX 随机  Y 换位  满员准备" if team_mode else "左右选人   A 准备"
	if votes_locked():
		keys="双方确认后自动开始\nB 取消准备" if commands.pad else "双方确认后自动开始\n回车 取消准备"
	elif net.seat==0:
		keys+="\n肩键换图   返回键切换赛制" if commands.pad else "\nM 换图   Tab 切换赛制"
	if MobileDisplay.uses_touch():
		keys="点头像选人" + ("\n点地图切换场地" if net.seat==0 else "\n满员后投图")
		if votes_locked():keys="等待对方准备\n可点取消准备"
	if state.has_ballot() and not votes_locked():
		keys="点我方地图投票" if MobileDisplay.uses_touch() else "肩键投图　A 准备" if commands.pad else "M 投图　回车准备"
		keys+="\n"+("异图各半" if state.ballot(0)!=state.ballot(1) else "同图直入")
	$SelectionKeys.text=keys


func sync_room() -> void:
	if not is_inside_tree(): return
	var key:=[net.draft.state.version,net.draft.state.session,net.draft.sequence,net.draft.waiting(),
			net.phase,net.seat,preparing,_message,_connected(),_reserved()]
	if key==_seen: return
	_seen=key
	var old_session:=state.session
	var old_revision:=state.revision
	var old_stage:=selection_map()
	var old_mode:=state.mode
	var old_locks:=locks.duplicate()
	net.draft.copy_view(state,net.seat)
	if state.session!=old_session:
		_message=""
		_advertised.clear()
	elif old_revision!=state.revision and net.phase==net.ROOM and net.seat in [0,1] and old_locks[net.seat] and not locks[net.seat]:
		_message="对阵已更新，请重新确认"
	if old_mode!=state.mode:
		_pad_side=[0,1]
	if old_stage!=selection_map():
		_refresh_map_preview(true)
	if net.phase==net.ROOM and not preparing and not net.draft.waiting() and lobby.packs!=null:
		var config:=state.config()
		if not config.is_empty() and config.ticket!=_advertised:
			_advertised=config.ticket
			_warm_at=Time.get_ticks_msec()+380
			lobby.packs.require_pack("battle")
	$ModeInfo.text="我方 P%d    /    "%(net.seat+1)+("已就绪" if votes_locked() else "选择角色")
	for i in 2:
		var mine:bool=i==net.seat
		var offline:bool=net==NetRoom and not NetRoom.online[i]
		var vacant:bool=net==NetRoom and not NetRoom.occupied[i]
		var who:="我方" if mine else "电脑" if net==NetRoom and NetRoom.cpu[i] else "对手"
		var status:="待加入" if vacant else "离线" if offline else "就绪" if locks[i] else "选角"
		var tag:Label=get_node("RosterTagP%d/TagText"%(i+1))
		tag.text=who+" "+status
		tag.position.x=4 if i==0 else -4
		tag.add_theme_font_size_override("font_size",9)
		if selected(i)!=_wheel_active[i]:
			refresh(i,true,true)
	_draw_draft()
	if old_mode!=state.mode or old_locks!=locks or get_viewport().gui_get_focus_owner()==null:
		_update_focus(net.seat)
