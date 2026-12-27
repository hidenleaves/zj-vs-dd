extends SceneTree
## Verify the single prop in both facings without advancing a real battle.
const Cast=preload("res://scripts/presentation/entrance_cast.gd")
const S=Cast.Blades.Spear
const Match=preload("res://scripts/combat/match_config.gd")
const Wire=preload("res://scripts/net/protocol.gd")
var failures:=0
var checks:=0
var tip_step:=0.
var butt_step:=0.
var wrist_error:=0.
var stride:=0.
var tilt:=[90.,0.]
var turns:=0.
var active_cels:={}
var support_cels:={}
var peak:=0.


func expect(good:bool,msg:String):
	checks+=1
	if not good:
		failures+=1
		if failures<=10:printerr("FAIL ",msg)


func record(c,i:int)->Array:
	var pose=c.motions[i]
	var p=c.actors[i]
	var v:=[p.x,p.y,p.face,p.grounded,pose.frame,pose.sprite.region,pose.sprite.atlas]
	if pose.has_meta(&"lance_entry"):
		var a=pose.get_meta(&"lance_entry")
		if p.has_meta(&"intro_art"):
			var page=p.get_meta(&"intro_art")
			v.append_array([page.sheet,page.region(),page.offset])
		v.append_array([a.age,a.form,a.hand,a.angle,a.tip,a.carried,a.orbit,a.span])
	return v


func verify(mask:int,reverse:bool):
	var d:=Cast.D.new()
	var slot:=Match.Roster.IDS.find("yanchi")
	if not Match.apply(d,Match.create(1,[[slot],[slot]],1,1)):
		expect(false,"setup")
		return
	if reverse:
		for i in 2:
			d.players[i].x=480-320*i
			d.players[i].face=2*i-1
	var stamp:=Wire.digest(d)
	var c:=Cast.new()
	var lag:=Cast.new()
	c.start(d,mask)
	lag.start(d,mask)
	var previous:=[null,null]
	var begin:=[0.,0.]
	var heels:=[null,null]
	var feet:=[null,null]
	for k in c.duration+1:
		c.sync(k)
		var sampled:=k%13==0 or k in [Cast.FIRST+S.PULL,Cast.REPLY+S.PULL,c.duration-1,c.duration]
		if sampled:lag.sync(k)
		for i in 2:
			var p=c.actors[i]
			var pose=c.motions[i]
			var t:=k-c.first_tick(i)
			var has:bool=pose.has_meta(&"lance_entry")
			if sampled:expect(record(c,i)==record(lag,i),"late packet changed spear at %d"%k)
			if not (mask & (1<<i)) or t>=S.IDLE:
				if k>=c.duration-1:expect(pose.frame==pose.NEW+40,"last cel matches first playable spear")
				expect(not has and p.x==d.players[i].x and p.y==d.players[i].y and p.grounded,"idle or survivor moved")
				continue
			expect(has,"arrival component missing")
			if not has:continue
			var a=pose.get_meta(&"lance_entry")
			if t<0:
				expect(a.age<0 and a.form<0,"waiting fighter on stage too early")
				continue
			expect(a.age==t and (a.form<0)==(t<S.CHASE),"prop before body")
			if t>=S.CHASE:
				expect(p.has_meta(&"intro_art"),"arrival page missing")
				var page=p.get_meta(&"intro_art")
				expect(page.sheet.resource_path==Match.Roster.ENTRY_ROOT%"yanchi"+"arrival.png","combat page used")
				expect(page.region()==Rect2(a.form%4*176,a.form/4*144,176,144) and page.frame==a.form,"wrong entrance drawing")
				expect(a.form>=0 and a.form<S.PALM.size(),"invalid grip cell")
				expect(p.y<=a.home.y,"athlete below floor at %d"%t)
			if t>=S.CHASE:
				var here:Vector2=Vector2(p.x,p.y)+a.page.offset*Vector2(p.face,1)
				active_cels[a.form]=true
				if t>=S.PULL and t<S.LAND:
					expect(not p.grounded and here.y<a.home.y,"airborne arc t=%d"%t)
					if t==(S.PULL+S.LAND)/2:peak=a.home.y-here.y
					if t>=S.LAND-6:expect(here.y>feet[i].y+1.4,"descent lacks acceleration")
				if t>=S.LAND:
					expect(p.grounded and here.y==a.home.y,"kneeling contact slipped t=%d"%t)
					if t in range(S.LAND+1,S.LAND+7):expect(a.form==29,"knee failed to cushion")
				if t>=S.PULL:
					stride=maxf(stride,here.distance_to(feet[i]))
					expect(here.distance_to(feet[i])<6.,"jump in mass at %d"%t)
				feet[i]=here
			var dir:=Vector2.from_angle(a.angle)
			if t>=S.IMPACT and t<S.PULL:
				var degrees:=rad_to_deg(a.angle)
				tilt[0]=minf(tilt[0],degrees)
				tilt[1]=maxf(tilt[1],degrees)
				expect(absf(degrees-45.)<5.,"planted spear straightened")
				expect((a.tip-dir*S.EMBED).distance_to(S.MARK)<.001,"insertion point slid on the floor")
			if t==S.CATCH:expect(a.carried and p.y<a.home.y and not p.grounded,"must grab before landing")
			if t>=S.CATCH and t<S.IDLE:
				var grip:Vector2=Vector2((p.x-a.home.x)*p.face,p.y-a.home.y)+a.page.offset+S.grip(a.form)
				var err:=absf((a.tip-grip).cross(dir))
				wrist_error=maxf(err,wrist_error)
				expect(a.carried and grip.distance_to(a.hand)<.0001 and err<.002 and (a.tip-grip).dot(dir)>0 and a.tip.distance_to(grip)<a.span,"pole left the painted single hand at t=%d form=%d grip=%s hand=%s span=%.2f reach=%.2f err=%.4f"%[t,a.form,grip,a.hand,a.span,a.tip.distance_to(grip),err])
				if t>=S.READY:
					support_cels[a.form]=true
					var other:Vector2=grip+(S.SUPPORT[a.form]-S.PALM[a.form])*.5
					expect(absf((a.tip-other).cross(dir))<.002,"support hand missed shaft")
				if t>=S.PULL:
					expect(a.tip.y<0 and (a.tip-dir*a.span).y<0,"tip or tail clips ground after pull")
					var travel:float=a.tip.distance_to(previous[i])
					tip_step=maxf(tip_step,travel)
					butt_step=maxf(butt_step,(a.tip-dir*a.span).distance_to(heels[i]))
					expect(butt_step<28.,"abrupt tail jump t%d travel %.2f"%[t,butt_step])
					expect(travel<25.,"abrupt tip jump t%d travel %.2f"%[t,travel])
					if t<S.TURN:expect(absf((a.tip-S.MARK).cross(Vector2.from_angle(S.SLOPE)))<.01,"blade did not clear along shaft")
				if t==S.TURN:begin[i]=a.angle
				if t>=S.WAIST and t<S.RELEASE:
					expect(a.form in S.SPIN and a.span>=S.LENGTH*.319 and a.span<=S.LENGTH+.001,"waist projection")
					if t==S.WAIST+6:expect(a.span<.36*S.LENGTH,"pole should turn toward camera")
					if t==S.RELEASE-1:expect(rad_to_deg(a.orbit)>350.,"waist turn incomplete")
				if t==S.WAIST-1:
					turns=rad_to_deg(begin[i]-a.angle)
					expect(turns>360. and turns<450.,"wrist circle incomplete")
				previous[i]=a.tip
				heels[i]=a.tip-dir*a.span
		expect(stamp==Wire.digest(d),"presentation edited fighters")


func _initialize():
	call_deferred("run")


func run():
	root.get_node("NetRoom").block_auto=true
	for mask in [3,1,2,0]:
		for reverse in [false,true]:verify(mask,reverse)
	expect(active_cels.size()==32 and support_cels.size()==9 and peak>30,"missing authored poses")
	print("SPEAR_ENTRY cels=",active_cels.size()," support=",support_cels.size()," height=",peak," tilt=",tilt," max grip error=",wrist_error," max body step=",stride," peak tip travel=",tip_step," peak heel travel=",butt_step," sweep degrees=",turns," checks=",checks," failures=",failures)
	quit(int(failures>0))
