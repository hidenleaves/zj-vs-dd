extends RefCounted
const ShenHD=preload("res://scripts/presentation/shen_hd.gd")
const MoHD=preload("res://scripts/presentation/mo_hd.gd")
const YanchiHD=preload("res://scripts/presentation/yanchi_hd.gd")
const ZJHD=preload("res://scripts/presentation/zj_hd.gd")
const InkHD=preload("res://scripts/presentation/ink_hd.gd")
const FoxHD=preload("res://scripts/presentation/fox_hd.gd")
const BoxerHD=preload("res://scripts/presentation/boxer_hd.gd")
const Trial=preload("res://scripts/presentation/qingya_hd.gd")
## Draw synchronously on the arena canvas. Never retain a match or advance simulation.

const Duel = preload("res://scripts/combat/duel.gd")
const SkillTrails = preload("res://scripts/presentation/fx/skill_trails.gd")
const River = preload("res://scripts/presentation/fx/ink.gd")
const FX = preload("res://scripts/presentation/combat_fx.gd")
const EquippedWeapons = preload("res://scripts/presentation/equipped_weapons.gd")
const HUD = preload("res://scripts/presentation/duel_hud.gd")
const Frame=preload("res://scripts/presentation/duel_camera.gd")
const Servo=preload("res://scripts/presentation/fx/servo.gd")
const Charge=preload("res://scripts/presentation/fx/charge.gd")
const Paint=preload("res://scripts/presentation/fx/painted.gd")
const BREAKOUT=preload("res://assets/vfx/painted/breakout.png")
const SkySword = preload("res://scripts/presentation/qingya_sky_sword.gd")
const XuanlingMotion = preload("res://scripts/characters/xuanling/motion.gd")
const FighterLight = preload("res://scripts/presentation/fighter_light.gd")
const State = Duel.Fighter.State
const COLORS = HUD.COLORS
const BOT = HUD.BOT
const Armor=preload("res://scripts/characters/zj/armor.gd")
const Layers=preload("res://scripts/presentation/duel_layers.gd")

class Exposure:
	var duel:Duel
	var playing:bool
	var subject:=-1
	var actors:Array
	var players:Array:
		get:return actors
	var freeze:int:
		get:return 0 if playing else duel.freeze
	var poses:Array
	var samples:Array
	var arrivals:=[null,null]
	var art:Array
	var quiet:bool
	var paper_ghost:bool
	var font:Font
	var tick:int


static func draw(canvas: Node2D) -> void:
	var duel: Duel = canvas.duel
	var entry=canvas.get("battle_intro")
	var playing:bool=entry!=null and entry.active and entry.cast.actors.size()==2
	var actors:Array=entry.cast.actors if playing else canvas.players
	var poses:Array=entry.cast.motions if playing else canvas.costumes
	var tick:int=entry.frame if playing else duel.tick
	var bow=canvas.get("victory")
	var subject:int=bow.subject if bow and bow.age>=16 and bow.cast.actors.size()==2 else -1
	if subject>=0:
		actors=bow.cast.actors
		poses=bow.cast.motions
		tick=bow.age
	var light:=FighterLight.bind(canvas)
	var art:=[null,null]
	var samples:=[poses[0],poses[1]]
	if Engine.has_meta(&"hd_action_sheets"):
		for i in 2:
			var lead=actors[i]
			var rival=actors[1-i]
			if lead.kind==1 and lead.move==1 and lead.state==State.ATTACK and lead.age<5 and rival.kind==7:
				poses[i].set_meta(&"_checked_jab",rival.state==State.GUARD and absi(lead.x-rival.x)<=46)

	var f:=Exposure.new()
	if playing:
		for i in 2:
			if actors[i].kind==6 and poses[i].has_meta(&"lance_entry"):
				f.arrivals[i]=poses[i].get_meta(&"lance_entry")
	var paper_ghost:bool=canvas.get("chapter_lead")!=null and canvas.chapter_lead.encounter=="shade"
	var font:Font = ThemeDB.fallback_font if canvas.get("chapter_duel") else HUD.Print.face(760)
	if canvas.get("venue")!=null:canvas.venue.contrast(canvas)
	# Ground sigils sit behind both fighters, including during the chase.
	if subject<0 and not playing and not canvas.debug_suppress_combat_fx:
		if paper_ghost:canvas.chapter_lead.stray.swell(canvas,actors[1])
		Charge.behind(canvas,canvas.hud.reduced or not GameInput.flash)
		for painter in actors:
			if painter.kind == 3 and not paper_ghost and painter.state == State.ATTACK and painter.move == 5:
				River.scenery(canvas,painter,canvas.hud.reduced)
				break
	if light:
		# Ground passes go beneath both fighters, even at close range.
		canvas.draw_set_transform(Vector2.ZERO)
		for side in 2:
			if subject>=0 and side!=subject:continue
			if f.arrivals[side] and f.arrivals[side].form<0:continue
			var actor:Duel.Fighter=actors[side]
			if samples[side]!=null and actor.kind in [4,5]:
				samples[side]=samples[side].drawing_pose(actor)
			var skin:=_prepare_body(canvas,light,actor,side,samples[side],tick,subject==side)
			var plane:=shadow_floor(actor,duel.platforms)
			var skip:int=samples[side].skip_height() if actor.kind==3 and samples[side]!=null else 0
			skin.ground(canvas,actor,280.+plane,skip,plane<0)
			art[side]=skin
	var quiet:=bool(canvas.hud.reduced or not GameInput.flash or not MobileDisplay.options.trails)
	f.duel=duel
	f.actors=actors
	f.subject=subject
	f.playing=playing
	f.poses=poses
	f.tick=tick
	f.quiet=quiet
	f.art=art
	f.samples=samples
	f.paper_ghost=paper_ghost
	f.font=font
	var layers=canvas.get("actor_layers")
	if layers and layers.submit(canvas,f,light):return
	for page in 7:paint(canvas,f,page)


# The same ordered passes paint regular, mirror, tutorial and story matches.
static func paint(canvas:Node2D,f:Exposure,page:int):
	canvas.draw_set_transform(Vector2.ZERO)
	if f.subject>=0 and (page==6 or page%2!=f.subject):return
	match page:
		0,1:_rear(canvas,f,page)
		2,3:_body(canvas,f,page-2)
		4,5:_gear(canvas,f,page-4)
		6:_contact(canvas,f)
	canvas.draw_set_transform(Vector2.ZERO)


# A short puff at the *stage* mark. It does not follow the returning leg,
# generate a contact, or shake the camera like an actual hit.
static func _rear(canvas:Node2D,f:Exposure,i:int):
	if f.arrivals[i]:
		f.arrivals[i].draw(canvas,f.samples[i],true,f.quiet or canvas.debug_suppress_combat_fx or not MobileDisplay.options.particles)
		return
	var caster:Duel.Fighter=f.actors[i]
	var duel:=f.duel
	var poses:=f.poses
	var samples:=f.samples
	var quiet:=f.quiet
	if caster.has_meta(&"intro_art"):
		if caster.works and samples[i]!=null:
			samples[i].layer(canvas,f,i,true,quiet or canvas.debug_suppress_combat_fx)
		return
	if _shared_ink(canvas,f,i):
		var contact_feet:=Vector2(int(Frame.pose(canvas,i)),XuanlingMotion.Y_GROUND+caster.y)
		if not canvas.debug_suppress_combat_fx:River.flourish(canvas,caster,samples[i],contact_feet,canvas.hud.reduced)
		if not canvas.debug_suppress_weapons:River.brush(canvas,caster,samples[i],contact_feet)
	if not canvas.debug_suppress_combat_fx:
		if _armored(canvas,caster) and Charge.visible(caster) and not duel.result:
			Servo.capacitor(canvas,caster,quiet)
		if caster.spirit and caster.state==State.ATTACK and caster.move==5:
			FX.summon_fire(canvas,caster,canvas.hud.reduced or not GameInput.flash)
		if caster.spirit and caster.state==State.ATTACK and caster.move in [3,7]:
			FX.rune(canvas,caster.summon_x,caster.age+(caster.summon_age if caster.move==7 else 0),canvas.hud.reduced,caster.summon_y)
		if _behind_pounce(canvas,caster):
			FX.spirit(canvas,caster,poses[i],canvas.hud.reduced or not GameInput.flash)
		if _back_wave(canvas,caster) and not duel.result:
			FX.swing(canvas,caster,COLORS[i],canvas.hud.reduced or not GameInput.flash,poses[i])
		if caster.kind in [4,5] and caster.state==State.ATTACK and caster.move==5 and poses[i]!=null:
			FX.character_ultimate(canvas,caster,poses[i].drawing_pose(caster),canvas.hud.reduced or not GameInput.flash)
	if caster.kind==8 and samples[i]!=null:
		samples[i].layer(canvas,f,i,true,quiet or canvas.debug_suppress_combat_fx)
	if f.subject>=0:return
	if not canvas.debug_suppress_combat_fx:
		var side:=i
		var fighter=caster
		var age:int=f.tick-fighter.break_at
		if age>=0 and age<Duel.Defense.PROTECT:
			var center:=Vector2(fighter.break_origin)+Vector2(0,249)
			# Each painted cel expands from the actor's original position.
			# Preserve the release cue even with particles and flash disabled.
			var frame:=mini(5,age/3)
			if quiet:frame=clampi(frame,1,4)
			var a:=(.76 if quiet else 1.)*(1.-smoothstep(10.,18.,age))
			Paint.pose(canvas,BREAKOUT,Vector2i(3,2),frame,center,Vector2(196,174) if not quiet else Vector2(147,127),a)
		if fighter.kind in [6,7] and samples[side]!=null:
			var origin:=Vector2(Frame.pose(canvas,side),XuanlingMotion.Y_GROUND+fighter.y)
			samples[side].effects(canvas,fighter,origin,true,quiet)
			if not quiet and (duel.awakening_mask() & (1 << side)):
				samples[side].draw_awakening(canvas,origin,canvas.cinematic,true)


# Keep the stroke and the floating brush behind both bodies on either seat.
# The pen path itself also bends inward at close distance.
static func _shared_ink(c,f:Exposure,i:int)->bool:
	if f.playing or f.subject>=0 or f.actors[i].kind!=3 or not Engine.has_meta(&"hd_action_sheets"):return false
	if c.get("chapter_lead")!=null or f.paper_ghost:return false
	var m=f.samples[i]
	return m!=null and m.clip in InkHD.SWINGS and InkHD.cell(m)!=null


static func _deferred_blade(p:Duel.Fighter)->bool:
	return p.kind==7 and p.state==State.ATTACK and p.confirmed and p.move in [1,2,3,7,10,11]


static func _body(canvas:Node2D,f:Exposure,i:int):
	if f.arrivals[i] and f.arrivals[i].form<0:return
	var actors:=f.actors
	var poses:=f.poses
	var samples:=f.samples
	var art:=f.art
	var tick:=f.tick
	var duel:=f.duel
	var quiet:=f.quiet
	var paper_ghost:=f.paper_ghost
	var p: Duel.Fighter = actors[i]
	var motion: Variant = samples[i]
	if i==0 and canvas.get("chapter_lead")!=null:
		canvas.chapter_lead.battle(canvas,p,tick)
		return
	var screen_x := p.x if f.subject>=0 or f.playing else int(Frame.pose(canvas, i))
	var chapter=canvas.get("chapter_lead")
	var skip_height: int = motion.skip_height() if p.kind == 3 and motion != null else 0
	if canvas.get("chapter_duel") or canvas.get("adventure_battle"):
		var shadow_y:=280.0 if chapter!=null else 280.+p.y
		canvas.draw_set_transform(Vector2(screen_x,shadow_y),0,Vector2(1,0.18))
		var lift:=clampf(-(p.y-skip_height)/145.,0.,1.) if chapter!=null else 0.
		canvas.draw_circle(Vector2.ZERO,24.-skip_height*.3-lift*6.,Color(.09,.13,.22,.6-lift*.32) if chapter!=null else Color("17203999"))
	else:
		var support:=shadow_floor(p,duel.platforms)
		var factor:=smoothstep(1.,116.,support-p.y+skip_height)
		canvas.draw_set_transform(Vector2(screen_x,280+support),0,Vector2(1,.163))
		if not art[i]:
			canvas.draw_circle(Vector2.ZERO,lerpf(23.,11.,factor),Color("101128",.56-.36*factor))
		if factor<.73:
			canvas.draw_circle(Vector2.ZERO,12.-6.*factor,Color("0d1025",.51*(1.-factor)))
	if p.has_meta(&"intro_art"):
		var page=p.get_meta(&"intro_art")
		page.paint(canvas,p,poses[i],art[i],quiet or canvas.debug_suppress_combat_fx or not MobileDisplay.options.particles)
		return
	if paper_ghost and i==1:
		canvas.draw_set_transform(Vector2.ZERO)
		chapter.stray.fight(canvas,p,tick)
		if canvas.debug_boxes:FX.ink(canvas,p,true)
		return
	if chapter!=null and chapter.encounter in ["trial","monk"]:
		canvas.draw_set_transform(Vector2.ZERO)
		chapter.sentry.fight(canvas,p,tick)
		if p.state==State.ATTACK and p.move==4 and not canvas.debug_suppress_combat_fx and not duel.result:
			SkillTrails.draw(canvas,p,canvas.hud.reduced or not GameInput.flash or not MobileDisplay.options.trails)
		return
	if p.kind==8 and motion!=null:
		canvas.draw_set_transform(Vector2.ZERO)
		motion.layer(canvas,f,i,false,quiet or canvas.debug_suppress_combat_fx)
	elif motion == null:
		_draw_robot(canvas,i,p,tick,art[i],f.subject==i)
	else:
		canvas.draw_set_transform(Vector2.ZERO)
		var feet := Vector2(screen_x, XuanlingMotion.Y_GROUND + p.y)
		if p.kind==7 and not canvas.debug_suppress_weapons:
			motion.draw_weapon(canvas,feet,p,true)
		if p.kind==6:
			if not canvas.debug_suppress_weapons:
				var back_slot:=YanchiHD.slot(p,motion)
				if back_slot>=0:
					YanchiHD.weapon(canvas,back_slot,feet,motion.display_side(p),true)
				else:motion.draw_lance(canvas,feet,true)
			feet.x+=motion.rig.shift
		var tint := Color.WHITE
		var opponent=actors[1-i]
		if p.state==State.STUN and opponent.kind==6 and opponent.state==State.ATTACK \
				and opponent.move==5 and opponent.confirmed and not quiet and not canvas.debug_suppress_combat_fx:
			# A cool accent on the struck sprite only. Never flash the whole scene.
			var chill:=1.-smoothstep(0.,5.,opponent.age-opponent.last_hit)
			tint=tint.lerp(Color(1.,1.22,1.51),chill)
		if chapter!=null:
			tint = chapter.echo_tint(chapter.encounter,tint.lerp(chapter.stage_tint,.68))
		if p.state == State.STUN and GameInput.flash and not canvas.hud.reduced and poses[i].time < 4:
			tint = tint.lerp(Color(1.22,.76,.76),.4) if chapter!=null and chapter.encounter in ["guard","shade"] else Color(1.22,.76,.76)
		if motion.get("is_atlas_motion"):
			if p.kind in [4, 5]:
				if not art[i]:motion = motion.drawing_pose(p)
				if chapter!=null and chapter.encounter=="boss" and i==1:
					chapter.outfit(motion)
			if p.kind in [4,5] and p.state == State.DASH and not canvas.debug_suppress_combat_fx:
				FX.character_dash(canvas,p,motion,canvas.hud.reduced or not GameInput.flash or not MobileDisplay.options.trails)
			var character_scale := float(motion.pose_scale)
			var draw_feet: Vector2 = feet + motion.visual_offset
			var draw_angle: float = 0.0
			var weapon_face := float(motion.facing_scale(int(motion.facing)))
			if not canvas.debug_suppress_weapons:
				EquippedWeapons.draw_behind(
					canvas,
					p,
					motion,
					draw_feet,
					draw_angle,
					weapon_face,
					character_scale,
					tint
				)
			canvas.draw_set_transform(
				draw_feet,
				draw_angle,
				Vector2(weapon_face * character_scale, character_scale)
			)
			if p.kind == 5 and p.state == State.ATTACK and p.move == 8:
				SkySword.draw_seal(canvas, motion, p.age, tint, not canvas.debug_suppress_combat_fx)
			elif art[i]:
				art[i].body(canvas,tint)
			else:
				canvas.draw_texture(motion.texture(),-motion.anchor,tint)
			canvas.draw_set_transform(Vector2.ZERO)
			if not canvas.debug_suppress_weapons:
				EquippedWeapons.draw_front(
					canvas,
					p,
					motion,
					draw_feet,
					draw_angle,
					weapon_face,
					character_scale,
					tint, bool(canvas.get("chapter_duel")), not canvas.get("chapter_duel") and not canvas.get("adventure_battle")
				)
			if not f.playing and p.kind in [4, 5] and p.state in [State.GUARD, State.BLOCK] and not canvas.debug_suppress_combat_fx:
				FX.duelist_guard(canvas, p, motion, draw_feet, canvas.hud.reduced or not GameInput.flash)
		elif p.kind==1 and not art[i]:
			var origin := feet - XuanlingMotion.PIVOT
			canvas.draw_texture_rect(BoxerHD.body(motion),Rect2(origin,Vector2(80,64)),false,tint)
		else:
			var pivot := Vector2(72,89) if p.kind==6 else Vector2(motion.pivot()) if p.kind in [3,7] else Vector2(120,96) if p.kind==2 and motion.using_sheet else XuanlingMotion.PIVOT
			var shared_ink:bool=p.kind==3 and _shared_ink(canvas,f,i)
			if p.kind == 3 and not shared_ink and not canvas.debug_suppress_combat_fx:
				if not f.playing or (not canvas.debug_suppress_weapons and MobileDisplay.options.particles):
					River.flourish(canvas,p,motion,feet,quiet if f.playing else canvas.hud.reduced)
			var ink_rear:bool=p.kind==3 and not canvas.debug_suppress_weapons and InkHD.back_pen(motion) and InkHD.cell(motion)!=null
			if ink_rear and not shared_ink:River.brush(canvas,p,motion,feet)
			if art[i]:
				art[i].body(canvas,tint)
			elif p.kind==6 and YanchiHD.slot(p,motion)>=0:
				YanchiHD.body(canvas,YanchiHD.slot(p,motion),feet,motion.display_side(p),tint)
			elif p.kind==3 and InkHD.cell(motion)!=null:
				canvas.draw_texture_rect(InkHD.cell(motion),InkHD.rect(motion,feet),false,tint)
			elif p.kind==7 and ShenHD.slot(p,motion)>=0:
				ShenHD.body(canvas,motion,ShenHD.slot(p,motion),ShenHD.foot(p,motion,ShenHD.slot(p,motion),feet),tint)
			elif p.kind==7:
				canvas.draw_texture_rect(motion.texture(),motion.body_rect(feet),false,tint)
			elif p.spirit and FoxHD.card(motion)!=null:
				canvas.draw_texture_rect(FoxHD.card(motion),FoxHD.rect(feet,FoxHD.card(motion)),false,tint)
			elif p.spirit and motion.down_visual>=0:
				canvas.draw_texture(motion.down_texture(),feet-pivot,tint)
			else:
				canvas.draw_texture(motion.battle_texture(p) if p.kind in [2,6] else motion.texture(),feet-pivot,tint)
			if p.spirit:FoxHD.draw_cub(canvas,motion,feet,tint)
			if p.kind == 3 and not canvas.debug_suppress_weapons:
				if not ink_rear and not shared_ink:
					River.brush(canvas,p,motion,feet)
	canvas.draw_set_transform(Vector2.ZERO)
	if p.kind==7 and not canvas.debug_suppress_weapons:
		# Keep the attacking hand's weapon above a struck fighter's
		# equipment, independent of which side draws first. Rear parts
		# remain behind the owner and are never stamped twice.
		if not _deferred_blade(p):
			motion.draw_weapon(canvas,Vector2(screen_x,XuanlingMotion.Y_GROUND+p.y),p,false)
	if f.subject<0 and p.kind in [6,7] and not canvas.debug_suppress_combat_fx:
		motion.effects(canvas,p,Vector2(screen_x,XuanlingMotion.Y_GROUND+p.y),false,quiet)
	if chapter!=null and chapter.encounter=="guard" and p.state==State.FREE and p.grounded and not p.moving:
		chapter.eyes(canvas,chapter.encounter,Vector2(screen_x,280+p.y),p.visual_facing,tick)
	var center := Vector2(p.x,p.y+250)
	var angle := 0.0 if p.face > 0 else PI
	if f.subject>=0 or f.playing:return
	if not art[i] and p.state == State.DASH and MobileDisplay.options.trails and not canvas.hud.reduced and p.kind not in [3,4,5,7,8]:
		for k in 5:
			var origin := center + Vector2(0,k*8-15)
			canvas.draw_line(origin,origin-Vector2(p.direction*(35+8*(k%3)),0),Color(COLORS[i],0.55),2)
	# Imported fighters already carry their own guard pose; keep the arc only for base ZJ.
	if p.state in [State.GUARD,State.BLOCK] and p.kind==0 and not p.spirit:
		if canvas.get("venue")==null:
			for k in 3:
				canvas.draw_arc(center,34-k*3,angle-1.3,angle+1.3,18,Color(COLORS[i],1.0-k*0.36),2)
		elif not canvas.debug_suppress_combat_fx:
			var brace:=center+Vector2(p.face*25.,0.)
			var opacity:=.28 if p.state==State.BLOCK else .69
			FX.DuelContact.paint(canvas,1,brace,Vector2(25,66),-p.face,opacity)
	var hit := p.strike()
	if not _armored(canvas,p) and p.kind not in [7,8] and p.state == State.ATTACK and p.move == 4:
		if not canvas.debug_suppress_combat_fx and not duel.result:
			SkillTrails.draw(canvas,p,canvas.hud.reduced or not GameInput.flash or not MobileDisplay.options.trails)
	elif p.kind == 3 and not canvas.debug_suppress_combat_fx:
		FX.ink(canvas,p,canvas.debug_boxes)
	elif p.kind == 2 and p.state == State.ATTACK and p.move == 5:
		if hit.has_area() and not canvas.debug_suppress_combat_fx:
			canvas.draw_texture(Duel.Pixels.RASEN[p.age % 2], Vector2(hit.position) + Vector2(0,280))
	elif not _armored(canvas,p) and p.kind not in [6,7,8] and p.state==State.ATTACK and not duel.result and not canvas.debug_suppress_combat_fx and not (p.kind==1 and p.move==7) and not (p.spirit and p.move in [3,5,8]) and not (p.kind==2 and p.move in [1,2,3]):
		if not _back_wave(canvas,p):
			FX.swing(canvas,p,COLORS[i],canvas.hud.reduced or not GameInput.flash or not MobileDisplay.options.light,motion)
	if canvas.debug_boxes:
		if canvas.get("chapter_duel") or canvas.get("adventure_battle"):
			canvas.draw_rect(Rect2(p.x-20,228+p.y,40,52),Color.CYAN,false,1)
		var hurt := p.hurt()
		if hurt.has_area():
			hurt.position.y += 280
			canvas.draw_rect(hurt,Color.GREEN if canvas.get("chapter_duel") or canvas.get("adventure_battle") else Color.CYAN,false,1)
		var live_hit: Rect2 = canvas.debug_current_hits[i]
		if live_hit.has_area():
			canvas.draw_rect(live_hit,Color.RED,false,2)
		elif canvas.debug_history_ttl[i] > 0 and canvas.debug_history_hits[i].has_area():
			_draw_dashed_rect(canvas, canvas.debug_history_hits[i],Color(0.78,0.80,0.84,0.95),5.0,4.0,1.5)
		elif p.state == State.ATTACK and p.move > 0 and p.age < int(p.moves[p.move].start):
			var configured: Rect2 = FX.attack_bounds(p)
			if configured.has_area():
				_draw_dashed_rect(canvas, configured,Color(0.56,0.58,0.62,0.38),3.0,3.0,1.0)


static func _gear(canvas:Node2D,f:Exposure,i:int):
	if f.arrivals[i]:
		f.arrivals[i].draw(canvas,f.samples[i],false,true)
		return
	if f.actors[i].has_meta(&"intro_art"):return
	var duel:=f.duel
	var actors:=f.actors
	var poses:=f.poses
	var samples:=f.samples
	var quiet:=f.quiet
	if not canvas.debug_suppress_combat_fx:
		var keeper=actors[i]
		if _armored(canvas,keeper) and f.subject<0:
			for spark in canvas.sparks:
				if spark.event.has("conductor") and spark.event.source==i:
					Servo.impact(canvas,spark.event,spark.age,quiet or not MobileDisplay.options.particles)
		if keeper.kind==8 and samples[i]!=null and samples[i].drawing!=null:
			var left:int=keeper.works.spider.bound_until-duel.tick
			if left>0:samples[i].drawing.draw_silk(canvas,actors[1-i],left,quiet)
	if not canvas.debug_suppress_weapons:
		var owner: Duel.Fighter = actors[i]
		if owner.kind==6 and samples[i]!=null:
			# Keep the upright blade visible regardless of player order.
			var point:=Vector2(owner.x if f.subject>=0 or f.playing else Frame.pose(canvas,i),280+owner.y)
			var yd:=YanchiHD.slot(owner,samples[i])
			if yd>=0:
				YanchiHD.weapon(canvas,yd,point,samples[i].display_side(owner))
			else:
				samples[i].draw_lance(canvas,point,false)
		if f.subject>=0 or f.playing:return
		if not owner.fan.is_empty() and poses[i]!=null:
			var petals: bool = not canvas.debug_suppress_combat_fx and not canvas.hud.reduced
			if owner.fan_visible_in_flight():
				EquippedWeapons.draw_flying_fan(canvas, owner, poses[i].drawing_pose(owner), petals)
			elif petals and owner.fan.lost > owner.FAN_LOST_TICKS - 16:
				var fan_pose = poses[i].drawing_pose(owner)
				FX.settle_fan_petals(canvas, fan_pose.fan_path, owner.fan, owner.FAN_LOST_TICKS - owner.fan.lost)
		if _deferred_blade(owner):
			var at:=Vector2(int(Frame.pose(canvas,i)),XuanlingMotion.Y_GROUND+owner.y)
			samples[i].draw_weapon(canvas,at,owner,false)
	if not canvas.debug_suppress_combat_fx:
		var caster: Duel.Fighter = actors[i]
		if caster.kind == 5 and caster.state == State.ATTACK and caster.move == 8:
			if caster.flying_sword:
				SkySword.flying(canvas,caster,canvas.hud.reduced or not GameInput.flash)
			else:
				SkySword.draw(canvas, caster, canvas.hud.reduced or not GameInput.flash)
		if i==0 and canvas.get("chapter_lead")!=null:return
		if caster.kind==1 and caster.state==State.ATTACK and caster.move==7:
			FX.swing(canvas,caster,COLORS[i],canvas.hud.reduced or not GameInput.flash,poses[i])
		if caster.spirit and caster.state==State.ATTACK and caster.move in [3,5,7,8] and not _behind_pounce(canvas,caster):
			FX.spirit(canvas,caster,poses[i],canvas.hud.reduced or not GameInput.flash)
		if not duel.wolves[i].is_empty():FX.wolf(canvas,duel.wolves[i])


static func _contact(canvas:Node2D,f:Exposure):
	var duel:=f.duel
	var actors:=f.actors
	var poses:=f.poses
	var paper_ghost:=f.paper_ghost
	var quiet:=f.quiet
	var font:=f.font
	var playing:=f.playing
	if not canvas.debug_suppress_combat_fx:
		if canvas.get("venue")!=null and not canvas.hud.reduced and MobileDisplay.options.particles:
			canvas.impact_art.draw_wakes(canvas)
		for spark in canvas.sparks:
			if canvas.get("chapter_lead")!=null and spark.event.blocked:
				canvas.chapter_lead.Post.brace(canvas,spark.event,spark.age,canvas.hud.reduced or not GameInput.flash)
				continue
			if spark.event.has("conductor"):continue
			if spark.event.has("plum_at"):
				var umbrella=poses[int(spark.event.source)]
				if umbrella!=null and umbrella.has_method("impact"):
					umbrella.impact(canvas,spark.event,spark.age,quiet or not MobileDisplay.options.particles)
					continue
			if spark.event.has("spear_at"):
				var lance=poses[int(spark.event.source)]
				if lance!=null and lance.has_method("impact"):
					lance.impact(canvas,spark.event,spark.age,quiet or not MobileDisplay.options.particles)
					continue
			if spark.event.get("source_kind",-1) == 3 and not paper_ghost:
				var pos := Vector2(spark.event.pos) + Vector2(0,280)
				River.stamp(canvas,13,pos,Vector2(45,35),spark.event.side,1.0-spark.age/14.0,-.8)
			FX.impact(canvas,spark.event,spark.age,canvas.hud.reduced or not GameInput.flash or not MobileDisplay.options.particles)

	# Player tags stay readable above flame, smoke and hit canvas.sparks.
	if not canvas.get("chapter_duel") and not canvas.get("adventure_battle") and not playing and not canvas.cinematic and not duel.result:
		_draw_tags(canvas,font)
	for i in 2:
		if canvas.get("chapter_duel") or not canvas.get("adventure_battle"): break
		var p:Duel.Fighter=actors[i]
		var screen_x:=XuanlingMotion.pose_x(p) if p.spirit else p.x
		var tag_y:int=196+p.y
		if p.kind == 3 and poses[i] != null:
			tag_y -= poses[i].skip_height()
		if p.kind == 2 and p.state == State.ATTACK and p.move == 5:
			tag_y -= roundi(22 * smoothstep(1,7,p.age) * (1 - smoothstep(11,17,p.age)))
		if p.spirit and p.state==State.ATTACK and p.move==5:
			tag_y-=roundi(21*smoothstep(1,15,p.age)*(1-smoothstep(88,103,p.age)))
		var other=actors[1-i]
		if other.spirit and other.state==State.ATTACK and other.move==5 and absi(other.x-p.x)<260:
			tag_y-=roundi(22*smoothstep(10,22,other.age)*(1-smoothstep(87,99,other.age)))
		var offset:=roundi(11*(1-smoothstep(42,64,absi(other.x-p.x)))*(1-smoothstep(6,28,absi(other.y-p.y))))
		screen_x=clampi(screen_x+offset*(-1 if p.x<other.x else 1),17,623)
		canvas.draw_rect(Rect2(screen_x-16,tag_y,32,17),Color("172039"))
		canvas.draw_string(font,Vector2(screen_x-8,tag_y+13),"P%d"%(i+1),0,-1,11,COLORS[i])
		canvas.draw_rect(Rect2(screen_x-16,tag_y+17,32*(1-p.cooldown/float(p.DASH_COOLDOWN)),2),COLORS[i])
	_draw_ultimate_cinematic(canvas, font)
	if NetRoom.phase == NetRoom.OVER and duel.result == "":
		canvas.draw_rect(Rect2(0,140,640,72),Color("0a0a20d8"))
		canvas.draw_rect(Rect2(0,140,640,1),Color("ffda9199"))
		canvas.draw_string(font,Vector2(0,168),NetRoom.note,HORIZONTAL_ALIGNMENT_CENTER,640,14,Color("ffda91"))
		canvas.draw_string(font,Vector2(0,194),"ESC 返回大厅     R 申请再战",HORIZONTAL_ALIGNMENT_CENTER,640,10,Color("f5eee6"))

static func _behind_pounce(canvas,p)->bool:
	return p.spirit and p.state==State.ATTACK and p.move in [3,7] \
			and not canvas.get("chapter_duel") and not canvas.get("adventure_battle")

static func _back_wave(canvas,p)->bool:
	return p.kind==1 and p.state==State.ATTACK and p.move==5 and p.age>=p.moves[5].start \
			and not canvas.get("chapter_duel") and not canvas.get("adventure_battle")

static func _draw_ultimate_cinematic(canvas: Node2D, font: Font) -> void:
	if canvas.cinematic.is_empty():
		return
	var index: int = int(canvas.cinematic.player)
	if canvas.get("chapter_lead")!=null:return
	if canvas.cinematic.has("awakening"):
		if canvas.hud.reduced or not GameInput.flash or canvas.debug_suppress_combat_fx:return
		for side in 2:
			if (canvas.duel.awakening_mask() & (1 << side)) and canvas.costumes[side]!=null:
				var feet:=Vector2(Frame.pose(canvas,side),XuanlingMotion.Y_GROUND+canvas.players[side].y)
				canvas.costumes[side].draw_awakening(canvas,feet,canvas.cinematic,false)
		return
	var age: int = int(canvas.cinematic.age)
	var total: int = maxi(1,int(canvas.cinematic.total))
	var u := clampf(float(age)/total,0.0,1.0)
	var fade := 1.0-smoothstep(0.72,1.0,u)
	if not canvas.get("chapter_duel") and not canvas.get("adventure_battle") and canvas.players[index].kind!=2:
		_cast_focus(canvas,index,age,fade)
		return
	if canvas.players[index].kind in [3, 4, 5]:
		# These two portraits feather into the arena without the rectangular cut-in.
		return
	var hue: Color = COLORS[index]
	canvas.draw_rect(Rect2(0,0,640,360),Color(0.02,0.025,0.07,0.16*fade))
	var focus := Vector2(320,250)
	var rays := 8 if canvas.hud.reduced else 16
	for ray in rays:
		var angle := TAU*ray/rays+age*0.025*(1 if ray%2 else -1)
		var near := focus+Vector2.from_angle(angle)*(104+(ray%3)*9)
		var far := focus+Vector2.from_angle(angle)*(230+(ray%5)*22)
		canvas.draw_line(near,far,Color(hue,0.10*fade),1)
	canvas.draw_circle(focus,88,Color(hue,0.05*fade))
	canvas.draw_rect(Rect2(0,34,640,2),Color(hue,0.82*fade))
	canvas.draw_rect(Rect2(0,322,640,2),Color(hue,0.82*fade))
	var title := "奥义"
	canvas.draw_string(font,Vector2(32,70),title,0,-1,20,Color(hue,0.86*fade))
	canvas.draw_string(font,Vector2(0,344),"ULTIMATE",HORIZONTAL_ALIGNMENT_CENTER,640,10,Color("fff5df",0.62*fade))
	if age<2 and GameInput.flash and not canvas.hud.reduced:
		canvas.draw_rect(Rect2(0,0,640,360),Color(1,1,1,0.08))

static func _prepare_body(canvas:Node2D,light:ShaderMaterial,p:Duel.Fighter,i:int,motion,tick:int,victory:bool) -> FighterLight:
	var skin:=FighterLight.new()
	if p.has_meta(&"intro_art"):
		var page=p.get_meta(&"intro_art")
		skin.prepare(light,page.sheet,page.region(),page.DEST,page.transform(p),p,i,canvas.duel.map_id)
		return skin
	if motion==null:
		if _armored(canvas,p):
			var pose:=_armor_pose(canvas,p,tick,victory)
			var hd_shell=ZJHD.page(p,tick,pose)
			skin.prepare(light,hd_shell if hd_shell else Armor.sheet(pose),ZJHD.rect(p,tick,pose) if hd_shell else Armor.cell(pose),ZJHD.dest(p,tick,pose) if hd_shell else Armor.RECT,_armor_transform(p),p,i,canvas.duel.map_id)
			return skin
		var frame:=Duel.Pixels.robot_frame(p,tick)
		skin.prepare(light,BOT,Rect2(frame%8*64,frame/8*64,64,64),Rect2(-32,-61,64,64),_robot_transform(p),p,i,canvas.duel.map_id)
		return skin
	var feet:=Vector2(int(Frame.pose(canvas,i)) if p==canvas.players[i] else p.x,XuanlingMotion.Y_GROUND+p.y)
	if p.kind==8 and MoHD.prepare(skin,light,p,i,canvas.duel.map_id,motion,feet,preload("res://scripts/presentation/action_sheets.gd").joint):
		return skin
	if p.kind==7 and ShenHD.prepare(skin,light,p,i,canvas.duel.map_id,motion,feet,preload("res://scripts/presentation/action_sheets.gd").joint):
		return skin
	if p.kind==6 and YanchiHD.prepare(skin,light,p,i,canvas.duel.map_id,motion,feet,preload("res://scripts/presentation/action_sheets.gd").joint,canvas.duel.platforms):
		return skin
	var tex:Texture2D
	var dest:Rect2
	var xform:=Transform2D.IDENTITY
	if motion.get("is_atlas_motion"):
		tex=motion.texture()
		dest=Rect2(-motion.anchor,tex.get_size())
		if p.kind in [4,5] and Trial.slot(motion)>=0:tex=Trial.card(Trial.slot(motion))
		var face:=float(motion.facing_scale(int(motion.facing)))
		var scale:float=motion.draw_scale() if p.kind==8 else motion.pose_scale
		xform=Transform2D(0.,Vector2(face,1.)*scale,0.,feet+motion.visual_offset)
	elif p.kind==3 and InkHD.cell(motion)!=null:
		tex=InkHD.cell(motion)
		dest=InkHD.rect(motion,feet)
	elif p.spirit or p.kind==1:
		tex=FighterLight.fox_cell(canvas,motion) if p.spirit else BoxerHD.body(motion)
		dest=FoxHD.rect(feet,tex) if p.spirit else Rect2(feet-XuanlingMotion.PIVOT,Vector2(80,64))
	else:
		tex=motion.battle_texture(p) if p.kind in [2,6] else motion.texture()
		var pivot:=Vector2(72,89) if p.kind==6 else Vector2(motion.pivot()) if p.kind in [3,7] else Vector2(120,96) if p.kind==2 and motion.using_sheet else XuanlingMotion.PIVOT
		dest=motion.body_rect(feet) if p.kind==7 else Rect2(feet-pivot,tex.get_size())
		if p.kind==6:dest.position.x+=motion.rig.shift
	skin.prepare(light,tex,Rect2(Vector2.ZERO,tex.get_size()),dest,xform,p,i,canvas.duel.map_id)
	return skin

static func _robot_transform(p:Duel.Fighter) -> Transform2D:
	var lean := Duel.Pixels.lean(p)
	if p.state in [State.DOWN,State.KO,State.RISE]:
		lean = -1.48 * (p.lock/10.0 if p.state == State.RISE else 1.0)
	var base := Vector2(p.x,280+p.y)
	var visual_face := int(p.visual_facing)
	if lean < -0.4:
		base += Vector2(28*visual_face,-16)*absf(lean)/1.48
	return Transform2D(lean*visual_face,Vector2(visual_face,1),0.,base)

static func _armored(canvas,p)->bool:
	return p.kind==0 and not p.spirit and not canvas.get("chapter_duel") and not canvas.get("adventure_battle")

static func _armor_transform(p)->Transform2D:
	return Transform2D(0.,Vector2(ZJHD.facing(p),1),0.,Vector2(p.x,280+p.y))

static func _armor_pose(canvas,p,tick:int,victory:bool)->int:
	if p.has_meta(&"entry_duration") and not victory:
		# Approach the first live breathing frame from the preceding idle
		# cycle. In a relay the fight resumes at the preserved match tick.
		tick=posmod(tick+1+int(p.get_meta(&"entrance_origin"))-int(p.get_meta(&"entry_duration")),Armor.IDLE.size()*8)
	var tip:=Vector2.ZERO
	if p.state==State.ATTACK and p.move in [1,2,3,4,5,6]:
		tip=Duel.Pixels.robot_hand(p).rotated(Duel.Pixels.lean(p))
	var frame:=Armor.pose(p,tick,victory,tip)
	if frame>=48 and canvas.debug_suppress_weapons:return Armor.FIRING[frame-48]
	return frame

static func _draw_robot(canvas:Node2D,i:int,p:Duel.Fighter,tick:int,art:FighterLight,victory:bool)->void:
	var flash:bool=p.state==State.STUN and GameInput.flash and not canvas.hud.reduced
	if _armored(canvas,p):
		var pose:=_armor_pose(canvas,p,tick,victory)
		var local:=_armor_transform(p)
		var color:=Color(1.5,.88,.86) if flash else Color.WHITE
		if art:art.body(canvas,color)
		else:
			canvas.draw_set_transform_matrix(local)
			var hd_shell=ZJHD.page(p,tick,pose)
			canvas.draw_texture_rect_region(hd_shell if hd_shell else Armor.sheet(pose),ZJHD.dest(p,tick,pose) if hd_shell else Armor.RECT,ZJHD.rect(p,tick,pose) if hd_shell else Armor.cell(pose),color)
		if not victory and p.state==State.ATTACK and p.move in [1,2,3,4,5,6]:
			var end:=Duel.Pixels.robot_hand(p)
			var tilt:=Duel.Pixels.lean(p)
			Servo.strike(canvas,p,pose,local,end.rotated(tilt),(end+Vector2(3,8)).rotated(tilt),color)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	var frame:=Duel.Pixels.robot_frame(p,tick)
	var tint:Color=Color(2,1,1) if flash else COLORS[i]
	if art:art.body(canvas,tint)
	canvas.draw_set_transform_matrix(_robot_transform(p))
	if not art:
		canvas.draw_texture_rect_region(BOT,Rect2(-32,-61,64,64),Rect2(frame%8*64,frame/8*64,64,64),tint)
	if p.kind:
		canvas.draw_rect(Rect2(-13,-53,25,8),Color("211b34"))
		canvas.draw_rect(Rect2(-10,-51,20,3),COLORS[i])
	if p.state == State.ATTACK:
		var hand := Duel.Pixels.robot_hand(p)
		var ext := hand.x
		var h := hand.y
		if p.move == 3 or p.move == 6:
			canvas.draw_line(Vector2(0,-14),Vector2(ext+3,h+8),Color("242337"),11)
			canvas.draw_rect(Rect2(ext-3,h+4,14,9),COLORS[i])
		canvas.draw_line(Vector2(2,-30),Vector2(ext,h),Color("242337"),12)
		canvas.draw_rect(Rect2(ext-6,h-6,13,12),COLORS[i])
		if p.move == 5 and not canvas.debug_suppress_combat_fx:
			canvas.draw_arc(Vector2(12,-30),12+p.age%12,0,TAU,20,Color.GOLD,3)

static func _draw_dashed_rect(canvas: Node2D,
	rect: Rect2,
	color: Color,
	dash: float = 5.0,
	gap: float = 4.0,
	width: float = 1.0
) -> void:
	if not rect.has_area():
		return
	var corners := [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
		rect.position,
	]
	for edge in 4:
		var start: Vector2 = corners[edge]
		var finish: Vector2 = corners[edge + 1]
		var length := start.distance_to(finish)
		if length <= 0.0:
			continue
		var offset := 0.0
		while offset < length:
			var end_offset := minf(length, offset + dash)
			canvas.draw_line(
				start.lerp(finish, offset / length),
				start.lerp(finish, end_offset / length),
				color,
				width
			)
			offset += dash + gap

static func shadow_floor(p,surfaces:Array)->int:
	if p.grounded:return p.support_y
	var nearest:=0
	for s in surfaces:
		if p.x>s.x_from and p.x<s.x_to and s.y>=p.y and s.y<nearest:nearest=s.y
	return nearest

static func tag_positions(canvas)->Array:
	var z:float=canvas.camera_zoom
	var tags:=[]
	for i in 2:
		var p=canvas.players[i]
		var x:float=Frame.pose(canvas,i)*z+canvas.position.x
		var y:float=(215.+p.y-Frame.tag_lift(canvas,i))*z+canvas.position.y-18.
		if Engine.has_meta(&"hd_action_sheets") and p.kind==8 and p.works.action=="追击":
			# Leave both heads clear while the companion comes over the shoulder.
			var edge:float=minf(p.x,p.works.x) if p.face>0 else maxf(p.x,p.works.x)
			x=(edge-30.*p.face)*z+canvas.position.x
		tags.append(Vector2(clampf(x,17,623),maxf(62.,y)).round())
	if absf(tags[0].y-tags[1].y)<21. and absf(tags[0].x-tags[1].x)<36.:
		var left:=0 if tags[0].x<=tags[1].x else 1
		var center:=clampf((tags[0].x+tags[1].x)*.5,36.,604.)
		tags[left].x=roundf(center-18)
		tags[1-left].x=roundf(center+18)
	for i in 2:
		var foe=canvas.players[1-i]
		var feet:Vector2=canvas.position+Vector2(Frame.pose(canvas,1-i),280.+foe.y)*z
		if absf(feet.x-tags[i].x)<35 and tags[i].y<feet.y+5 and tags[i].y+16>feet.y-60*z:
			var direction:=1 if (tags[i].x>=feet.x and feet.x<578) or feet.x<62 else -1
			tags[i].x=clampf(roundf(feet.x+direction*(28.*z+16)),17.,623.)
	return tags

static func _draw_tags(canvas,font:Font):
	# The opponent's tag is directly over the blade during a vertical pin.
	# Restore it as soon as the lance clears the victim.
	var visibility:=1.
	for p in canvas.players:
		if p.kind!=6 or p.state!=State.ATTACK:continue
		if p.move==4:
			visibility=minf(visibility,1.-smoothstep(7.,13.,p.age)*(1.-smoothstep(26.,32.,p.age)))
		elif p.move==5 and p.age>=13:
			visibility=minf(visibility,smoothstep(116.,124.,p.age))
	if visibility<=0.:return
	var positions:=tag_positions(canvas)
	var z:float=canvas.camera_zoom
	canvas.draw_set_transform(-canvas.position/z,0.,Vector2.ONE/z)
	for i in 2:
		var p=canvas.players[i]
		var tag:Vector2=positions[i]
		if HUD.Panels.obscures_tag(canvas.hud,tag):continue
		var hue:Color=COLORS[i]
		hue.a*=visibility
		var label:="P1" if i==0 else "P2"
		if i==1 and canvas.hud.training:label="靶"
		elif i==1 and (NetRoom.cpu_battle() or (GameInput.solo and NetDuel.phase==NetDuel.OFF and NetRoom.phase==NetRoom.OFF)):label="CPU"
		var w:=14 if label=="CPU" else 11
		var anchor:=tag+Vector2(0,2)
		canvas.draw_colored_polygon(PackedVector2Array([anchor+Vector2(-w+2,0),anchor+Vector2(w+2,0),
				anchor+Vector2(w,13),anchor+Vector2(-w,13)]),Color(Color("10132c"),.902*visibility))
		canvas.draw_string(font,anchor+Vector2(-w,10),label,HORIZONTAL_ALIGNMENT_CENTER,2*w,10,hue)
		canvas.draw_rect(Rect2(anchor.x-w,anchor.y+12,2*w*(1.-p.cooldown/float(p.DASH_COOLDOWN)),2),hue)
		canvas.draw_colored_polygon(PackedVector2Array([anchor+Vector2(-3,14),anchor+Vector2(3,14),anchor+Vector2(0,17)]),hue)
	canvas.draw_set_transform(Vector2.ZERO)

static func _cast_focus(canvas,index:int,age:int,fade:float):
	if canvas.hud.reduced or not GameInput.flash:return
	var z:float=canvas.camera_zoom
	var focus:Vector2=canvas.position+Vector2(Frame.pose(canvas,index),250.+canvas.players[index].y)*z
	if canvas.players[index].kind in [6,7]:
		var cel=canvas.costumes[index]
		if cel!=null and not canvas.debug_suppress_combat_fx:
			cel.cast(canvas,Vector2(Frame.pose(canvas,index),280.+canvas.players[index].y),age,fade)
		return
	canvas.draw_set_transform(-canvas.position/z,0.,Vector2.ONE/z)
	var ink:Color=COLORS[index]
	canvas.draw_rect(Rect2(0,0,640,360),Color(.027,.021,.076,.084*fade))
	for ray in 28:
		var a:=TAU*ray/28+sin(ray*1.3)*.06
		var dir:=Vector2.from_angle(a)
		var inner:=focus+dir*(128+23*sin(age*.18+ray*1.79)+12*(ray%4))
		var outer:=focus+dir*510
		canvas.draw_colored_polygon(PackedVector2Array([inner,outer,outer+dir.orthogonal()*(3+(ray%4)*3)]),Color(ink,.17*fade))
	canvas.draw_set_transform(Vector2.ZERO)
