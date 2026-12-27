extends SceneTree
## Logical contract for display-only cast, seat materials and hand-painted hits.
## Real colour/occlusion checks require actual viewport captures as well.
const Model=preload("res://scripts/combat/match_config.gd")
const R=Model.Roster
const Duel=preload("res://scripts/combat/duel.gd")
const Palette=preload("res://scripts/presentation/mirror_palette.gd")
const Contact=preload("res://scripts/presentation/duel_contact.gd")
const Cast=preload("res://scripts/presentation/entrance_cast.gd")
const Protocol=preload("res://scripts/net/protocol.gd")
var checks:=0
var failures:=0

class Screen extends Node2D:
	var duel
	func paint(_c,_f,_n):pass


func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",msg)


func _initialize():
	call_deferred("run")


func run():
	var renderer=load("res://scripts/presentation/arena_renderer.gd")
	root.get_node("NetRoom").block_auto=true
	var screen:=Screen.new()
	root.add_child(screen)
	var primary:=ShaderMaterial.new()
	primary.shader=renderer.FighterLight.LIGHT
	var shot=renderer.Exposure.new()
	for i in R.COUNT:
		for j in R.COUNT:
			var d:=Duel.new()
			screen.duel=d
			check(Model.apply(d,Model.create(1,[[i],[j]],0,1)),"setup")
			var stamp:=Protocol.digest(d)
			var style:=Palette.variant_for(d.players)
			check(style==(i if i==j else -1),"ordered pair %s %s"%[i,j])
			var layers=renderer.Layers.new()
			layers.install(screen,screen.paint)
			layers.install(screen,screen.paint)
			check(layers.panels.size()==(7 if i==j else 0),"only mirror pairs allocate")
			shot.actors=d.players
			check(layers.submit(screen,shot,primary)==(i==j),"conditional pass")
			if i==j:
				var cast:=Cast.new()
				cast.start(d,3)
				cast.sync(104)
				check(Palette.variant_for(cast.actors)==style,"matching cast")
				for seat in 2:
					check(cast.actors[seat]!=d.players[seat] and cast.actors[seat].kind==d.players[seat].kind,"stand-in independent")
				for n in 7:
					var panel=layers.panels[n]
					check(panel.visible and panel.material==(primary if n%2==0 else layers.alt),"material isolation")
				check(layers.alt.get_shader_parameter("thread_light")==Color(Palette.DYES.get(R.IDS[i], Palette.FALLBACK)[1]),"right textile")
			check(Protocol.digest(d)==stamp,"visual pass must not change simulation")
			if i==j and R.IDS[j]=="shenbaiye":
				d.players[1].umbrella.phase=2
				check(layers.submit(screen,shot,primary) and layers.alt.get_shader_parameter("after_dark"),"second form")
				d.players[1].umbrella.phase=0
				check(layers.submit(screen,shot,primary) and not layers.alt.get_shader_parameter("after_dark"),"return to day")
			for node in layers.panels:node.free()
	var match_state:=Duel.new()
	screen.duel=match_state
	check(Model.apply(match_state,Model.create(3,[[0,1,2],[2,0,1]],0,3)),"relay setup")
	var pages=renderer.Layers.new()
	pages.install(screen,screen.paint)
	check(pages.panels.size()==7,"substitute can mirror")
	for n in 3:
		shot.actors=match_state.players
		check(pages.submit(screen,shot,primary)==(n==1),"relay colour at %d"%n)
		if n==2:break
		match_state.result="P1 WINS"
		match_state.relay.settle(match_state)
		for k in Model.Relay.READY:match_state.advance([{},{}])
	for sheet in pages.panels:check(not sheet.visible and sheet.frame==null,"purge previous seat")
	for side in [-1,1]:
		for blocked in [false,true]:
			for y in range(-130,40,7):
				var target=match_state.players[1]
				target.y=-39
				var mark:={"pos":Vector2i(target.x+side*32,y),"side":side,"blocked":blocked}
				var original:=mark.duplicate(true)
				var at:=Contact.illustration(mark,target)
				check(mark==original,"untouched intersection")
				check((target.x-at.x)*side>0 and absi(at.x-target.x)<=19,"facing")
				check(target.y-at.y>=22 and target.y-at.y<=(33 if blocked else 28),"below face")
	check(Contact.GILT.get_size()==Vector2(576,384),"six painted cels")
	screen.free()
	print("V2_ART checks=",checks," failures=",failures)
	quit(int(failures>0))
