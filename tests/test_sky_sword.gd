extends SceneTree
const Duel = preload("res://scripts/combat/duel.gd")
const Protocol = preload("res://scripts/net/protocol.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	for side in [1,-1]:
		for mode in ["hit","dodge","block","walk","interrupt","platform"]:
			var d := Duel.new()
			var caster = d.players[0]
			var target = d.players[1]
			caster.select(5)
			target.select(4)
			caster.x = 96 if side==1 else 544
			target.x = 500 if side==1 else 140
			if mode=="platform":
				d.platforms = [{"x_from":110,"x_to":530,"y":-65}]
				target.support_y = -65
				target.y = -65
			var origin: int = caster.x
			var mark := Vector2i(target.x,target.y)
			var label := str(side)+str(mode)
			for tick in 44:
				if tick==9 and mode=="interrupt":
					caster.receive(target.moves[1],-side,false)
				var dodge: bool = mode=="dodge" and tick==14
				d.advance([{ranged=tick==0},{axis=-side if dodge or mode=="walk" else 0,burst=dodge,guard=mode=="block"}])
				if tick==1:
					var digest := Protocol.digest(d)
					caster.sword_mark.x+=1
					check(digest!=Protocol.digest(d),label+" mark hashed")
					caster.sword_mark.x-=1
				if tick==15:
					check(caster.sword_mark==mark,label+" mark stays locked")
					check(target.health==100,label+" warning harmless")
				if tick==17 and mode=="hit":
					check(caster.strike().get_center().x==mark.x and caster.strike().end.y==mark.y+caster.sky_tip(),label+" blade aligned")
			var recoil: int = -side * target.moves[1].push if mode=="interrupt" else 0
			check(caster.x==origin+recoil,label+" only incoming knockback moves caster")
			var expected := 86 if mode in ["hit","platform"] else 98 if mode=="block" else 100
			check(target.health==expected,label+" health "+str(target.health))
	print("SKY_SWORD checks=%d failures=%d"%[checks,failures])
	quit(int(failures>0))
