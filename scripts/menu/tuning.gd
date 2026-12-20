extends Control
const Print=preload("res://scripts/presentation/manga.gd")
const Roster=preload("res://scripts/characters/roster.gd")
const Moves=preload("res://scripts/combat/moves.gd")
# Preserve legacy overrides for rollback without mixing old and V2 timings.
const SAVE="user://balance_v2.cfg"
const FIELDS=["damage","stun","push","pause"]
const LIMITS=[100,90,150,15]
const LABELS=["每击伤害","硬直帧","击退距离","停顿帧"]
const Names=preload("res://scripts/presentation/move_labels.gd")
var cfg=ConfigFile.new()
var hero=OptionButton.new()
var move=OptionButton.new()
var boxes=[]
var status=Label.new()
var energy=SpinBox.new()
var enabled=CheckBox.new()
var dirty:=false

static func apply_local(p):
	var file=ConfigFile.new()
	if file.load(SAVE)!=OK: return
	apply_config(p,file)

static func apply_config(p,file:ConfigFile):
	if not file.get_value("global","enabled",false): return
	var h:=2 if p.spirit else (int(p.kind)+1 if p.kind>=2 else int(p.kind))
	p.energy=clampi(int(file.get_value(str(h),"energy",50)),0,100)
	for id in p.moves:
		var spec:Dictionary=p.moves[id]
		for j in FIELDS.size():
			var k=FIELDS[j]
			spec[k]=clampi(int(file.get_value("%d_%d"%[h,id],k,spec[k])),0,LIMITS[j])

func put(c:Control,x:int,y:int,w:int):
	add_child(c)
	c.position=Vector2(x,y)
	c.add_theme_font_size_override("font_size",14)
	c.size=Vector2(w,30)

func caption(s,x,y,w):
	var l=Label.new()
	l.text=s
	l.modulate=Color("f9ce85")
	put(l,x,y,w)

func _ready():
	Print.theme_for(self)
	cfg.load(SAVE)
	for field in [hero,move]:Print.popup(field.get_popup())
	caption("开发者模式    /    本地数值调整",36,14,380)
	enabled.text="启用自定义数值"
	enabled.button_pressed=cfg.get_value("global","enabled",false)
	put(enabled,430,14,185)
	enabled.toggled.connect(_toggle_enabled)
	for n in Roster.display_names(): hero.add_item(n)
	put(hero,38,61,155)
	put(move,214,61,178)
	caption("初始能量",421,61,88)
	put(energy,503,61,98)
	for j in 4:
		var x=38+146*j
		caption(LABELS[j],x,116,134)
		var box=SpinBox.new()
		box.max_value=LIMITS[j]
		put(box,x,148,124)
		boxes.append(box)
		box.value_changed.connect(_field_changed.bind(j))
	energy.value_changed.connect(_energy_changed)
	hero.item_selected.connect(_hero)
	move.item_selected.connect(_move)
	put(status,38,199,570)
	var buttons=["保存并应用","重置该角色","返回主菜单"]
	for i in 3:
		var b=Button.new()
		b.text=buttons[i]
		put(b,38+190*i,255,175)
		Print.button(b,Print.NAVY,Print.CYAN)
		b.pressed.connect(_click.bind(i))
	caption("仅影响单人、双人和训练。挑战、教程与联网使用默认值。",38,307,570)
	hero.select(1)
	_hero(1)
	hero.grab_focus()

func _draw():
	draw_rect(Rect2(0,0,640,360),Print.INK)
	Print.skew(self,0,0,373,43,Color("203350"),-18)
	Print.skew(self,0,0,19,43,Print.CYAN,-9)
	Print.tone(self,Vector2(380,4),8,8,Color("72efea24"))
	Print.skew(self,30,104,598,90,Color("1b2941"),-16)
	Print.skew(self,30,104,5,90,Print.CORAL,-16)
	Print.skew(self,29,231,574,1,Color("425573"))
	Print.text(self,"Esc  返回",513,323,11,Print.DIM,88,2)

func _hero(i):
	move.clear()
	var profile=Moves.profile(i-1 if i>=3 else int(i==1),i==2)
	for id in [1,2,3,7,10,11,4,9,5,6,8]:
		if profile.has(id): move.add_item(Names.caption(Roster.IDS[i],id)+" ×"+str(profile[id].get("hits",1)),id)
	energy.set_value_no_signal(cfg.get_value(str(i),"energy",50))
	move.select(0)
	_move(0)

func _move(_i):
	var id=move.get_selected_id()
	var v=Moves.profile(hero.selected-1 if hero.selected>=3 else int(hero.selected==1),hero.selected==2)[id]
	for j in 4:
		boxes[j].set_value_no_signal(cfg.get_value(_section(),FIELDS[j],v[FIELDS[j]]))
	status.text="默认值    %d 伤害   /   %d 帧硬直   /   %d 击退   /   %d 帧停顿"%[v.damage,v.stun,v.push,v.pause]

func _section():
	return "%d_%d"%[hero.selected,move.get_selected_id()]

func _save_field(v,j):
	cfg.set_value(_section(),FIELDS[j],int(v))

func _field_changed(v,j):
	_save_field(v,j)
	_mark_dirty()

func _energy_changed(v):
	cfg.set_value(str(hero.selected),"energy",int(v))
	_mark_dirty()

func _mark_dirty():
	dirty=true
	if not enabled.button_pressed:
		enabled.set_pressed_no_signal(true)
	status.text="有未保存的修改 · 保存后下一局生效"

func _toggle_enabled(on:bool):
	dirty=true
	status.text="自定义数值已启用" if on else "自定义数值已关闭，当前使用默认值"

func _click(i):
	if i==0:
		cfg.set_value("global","enabled",enabled.button_pressed)
		var ok=cfg.save(SAVE)==OK
		if ok:
			dirty=false
			status.text="保存成功 · 自定义数值已启用，下局生效" if enabled.button_pressed else "已保存，当前使用默认值"
		else:
			status.text="保存失败"
	elif i==1:
		for section in cfg.get_sections():
			if section==str(hero.selected) or section.begins_with(str(hero.selected)+"_"): cfg.erase_section(section)
		_hero(hero.selected)
		dirty=true
		status.text="已重置当前角色，点击保存以确认"
	else: get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _input(e):
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_click(2)
