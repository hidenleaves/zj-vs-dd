extends "res://scripts/select.gd"

# Protocol order starts with spirit, robot, boxer. Local portraits start with robot, boxer, spirit.
const SLOT := [2,0,1,3,4,5,6]
const Protocol = preload("res://scripts/net/protocol.gd")
var lobby
var net
var shown := [-1,-1]
var shown_map := -1
var pending := -1
var expires := 0
var state_key := ""
var warm_key := ""
var warm_at := 0
var preparing := false

func _process(_delta):
	if warm_at and Time.get_ticks_msec() >= warm_at:
		warm_at = 0
		if net.phase == net.ROOM:
			lobby.packs.warm_match(selected(0),selected(1),net.map_id)

func _ready() -> void:
	super()
	$SelectTitle.text = "联网选角"
	for i in 2:
		var side := "P%d" % (i+1)
		cards[i].accessibility_name = side + " 切换角色"
		for id in NAMES.size():
			var slot = portraits[i][id]
			slot.tag_label.text = side
			slot.tooltip_text = side + " · " + NAMES[id]
			slot.accessibility_name = slot.tooltip_text
	sync_room()

func selected(i:int) -> int:
	if i == net.seat and pending >= 0:
		return SLOT[pending]
	if squads.size()==2 and team_mode:return squads[i][edit_slot[i]]
	return SLOT[Relay.lead(net.choices[i])]

func selection_map() -> int:
	return net.map_id

func editable(i:int) -> bool:
	return net.phase == net.ROOM and i == net.seat and i in [0,1] and not net.votes[i]

func pick(i:int,id:int) -> void:
	if editable(i) and id in SLOT:
		_assign(i,id)
		pending = SLOT.find(id)
		expires = Time.get_ticks_msec()+1500
		lobby._pick(Relay.encode(squads[i]) if team_mode else pending)
		sync_room()

func cycle_map() -> void:
	if editable(0):
		lobby._change_map(1)

func fight() -> void:
	if net == NetRoom and net.phase == NetRoom.OVER:
		NetRoom.rematch()
	elif net.phase == net.ROOM and net.seat in [0,1]:
		if preparing: return
		var id := SLOT.find(selected(net.seat))
		if lobby.packs!=null and not net.votes[net.seat]:
			preparing = true
			var room:int = net.code
			while net.phase == net.ROOM and net.code == room:
				var pair := [selected(0),selected(1),net.map_id]
				if not await lobby.packs.ready_match(pair[0],pair[1],pair[2]):
					preparing = false
					return
				if pair == [selected(0),selected(1),net.map_id]: break
			preparing = false
			if net.phase != net.ROOM or net.code != room or net.seat < 0: return
			id = SLOT.find(selected(net.seat))
		lobby._toggle(Relay.encode(squads[net.seat]) if team_mode else id)

func back() -> void:
	lobby._back()

func _input(event:InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			back()
		elif event.keycode==KEY_M:
			get_viewport().set_input_as_handled()
			cycle_map()
		elif event.keycode in [KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT] and net.seat in [0,1]:
			get_viewport().set_input_as_handled()
			var direction := 1 if event.keycode in [KEY_D,KEY_RIGHT] else -1
			if map_button.has_focus() and event.keycode in [KEY_LEFT,KEY_RIGHT]:
				if editable(0): lobby._change_map(direction)
			else:
				var pos := CYCLE_ORDER.find(selected(net.seat))
				pick(net.seat,CYCLE_ORDER[posmod(pos+direction,CYCLE_ORDER.size())])

func _toggle_format():
	if not editable(0) or (net.votes[1] and not (net==NetRoom and NetRoom.cpu[1])):return
	team_mode=not team_mode
	lobby._pick(Relay.encode(squads[0]) if team_mode else SLOT.find(squads[0][0]))
	_draw_draft()

func _lock_team(i:int):
	if i==net.seat:fight()

func _shuffle_team(i:int):
	if editable(i):super(i)

func _focus_member(i:int,j:int):
	if editable(i):super(i,j)

func sync_room():
	if mode_button:
		mode_button.disabled=not editable(0)
		if net.seat!=0 and (net.choices[0]>=1000 or net.votes[0]):team_mode=net.choices[0]>=1000
		for i in 2:
			locks[i]=net.votes[i]
			if i!=net.seat or (team_mode and pending<0 and net.choices[i]>=1000):
				var ids:=Relay.decode(net.choices[i])
				var a:int=SLOT[Relay.lead(net.choices[i])]
				squads[i]=ids if not ids.is_empty() else [a,(a+2)%7,(a+4)%7]
			for j in 5:draft_buttons[i][j].disabled=i!=net.seat or (j<4 and locks[i])
		_draw_draft()
	if pending >= 0 and (not editable(net.seat) or pending == Relay.lead(net.choices[net.seat]) or Time.get_ticks_msec() >= expires):
		pending = -1
	var code := "直连" if net == NetDuel else "房间 "+Protocol.code_text(net.code)
	var info := "%s   ·   %s   ·   左右选人" % [code,net.connection_text()]
	if net == NetRoom and NetRoom.cpu[1]:
		info = "%s   ·   %s   ·   人机 %s   ·   左右选人" % [code,net.connection_text(),GameInput.ai_level_name(int(NetRoom.ai_level))]
	if $SelectSubtitle.text != info: $SelectSubtitle.text = info
	var key := str([net.phase,net.seat,net.votes,NetRoom.online,NetRoom.cpu,net.choices,net.map_id,pending])
	if key == state_key: return
	state_key = key
	var seated:bool=net.seat in [0,1]
	var locked:bool=seated and net.votes[net.seat]
	$ModeInfo.text=("我方 P%d    /    "%[net.seat+1]+("等待开战" if locked else "选择角色")) if seated else "进入房间"
	$SelectionKeys.text=("已就绪    /    回车取消" if locked else "A / D  选人    回车准备")+"\n"+("M  换场地" if editable(0) else "房主设置场地")+"    Esc  返回"
	if lobby.packs!=null:
		var plan := str([selected(0),selected(1),net.map_id])
		if warm_key != plan:
			warm_key = plan
			warm_at = Time.get_ticks_msec()+450
			if shown_map < 0: lobby.packs.require_pack("battle")
	for i in 2:
		var mine:bool = net.seat == i
		var offline:bool = net == NetRoom and not NetRoom.online[i]
		var is_cpu:bool = net == NetRoom and NetRoom.cpu[i]
		var side_title := "我方" if mine else ("电脑" if is_cpu else "对手")
		var status := "掉线" if offline else ("就绪" if net.votes[i] else "选角")
		var tag = get_node("RosterTagP%d/TagText" % (i+1))
		tag.text = side_title + " " + status
		tag.position.x = 5 if i==0 else -5
		tag.add_theme_font_size_override("font_size",9)
		for button in [cards[i]] + portraits[i]:
			button.disabled = not editable(i)
			button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		if shown[i] != selected(i):
			if shown[i] >= 0: refresh(i,true,true)
			shown[i] = selected(i)
	if shown_map != net.map_id:
		if shown_map >= 0: _refresh_map_preview(true)
		shown_map = net.map_id
	map_button.disabled = not editable(0)
	map_button.title_label.text = "地图选择  ▶" if editable(0) else "房主选图"
	fight_button.disabled = net.seat not in [0,1]
	var title := "申请再战" if net == NetRoom and net.phase == NetRoom.OVER else ("取消准备" if not fight_button.disabled and net.votes[net.seat] else "确认准备")
	fight_button.title_label.text = title
	fight_button.accessibility_name = title
