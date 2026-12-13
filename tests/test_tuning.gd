extends SceneTree

const Fighter = preload("res://scripts/combat/fighter.gd")
const Tuning = preload("res://scripts/menu/tuning.gd")

var checks := 0
var failures := 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var values := ConfigFile.new()
	values.set_value("global","enabled",true)
	values.set_value("3","energy",100)
	values.set_value("3_1","damage",42)
	values.set_value("3_1","stun",7)
	values.set_value("3_1","push",12)
	values.set_value("3_1","pause",2)
	var naruto = Fighter.new(0)
	naruto.select(2)
	Tuning.apply_config(naruto,values)
	check(naruto.energy==100,"custom starting energy applies")
	check(naruto.moves[1].damage==42,"custom damage applies")
	check(naruto.moves[1].stun==7,"custom stun applies")
	check(naruto.moves[1].push==12,"custom push applies")
	check(naruto.moves[1].pause==2,"custom pause applies")

	var disabled := ConfigFile.new()
	disabled.set_value("global","enabled",false)
	disabled.set_value("3_1","damage",99)
	var default_naruto = Fighter.new(0)
	default_naruto.select(2)
	var default_damage: int = default_naruto.moves[1].damage
	Tuning.apply_config(default_naruto,disabled)
	check(default_naruto.moves[1].damage==default_damage,"disabled config is ignored")

	var menu = load("res://scenes/tuning.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu.enabled.button_pressed=false
	menu.hero.select(3)
	menu._hero(3)
	menu.move.select(0)
	menu._field_changed(37,0)
	check(menu.enabled.button_pressed,"editing a field auto-enables custom values")
	check(menu.dirty,"editing marks the panel dirty")
	check(int(menu.cfg.get_value(menu._section(),"damage",0))==37,"edited field is kept in memory")
	menu.queue_free()
	await process_frame

	print("TUNING checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
