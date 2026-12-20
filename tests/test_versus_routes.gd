extends SceneTree
## Exercise real movement inputs. Every positive rise here starts on the
## previous landing, including the two jumps onto the mirror crown.
const Body=preload("res://scripts/motion.gd")
const Floors=preload("res://scripts/combat/stage_platforms.gd")
var visited:={}
var failures:=0

func route(id:int,x:int,steps:Array):
	var surfaces:=Floors.for_map(id)
	var p:=Body.new(x)
	p.right_wall=Floors.width_for(id)-32
	for segment in steps:
		var axis:int=segment[0]
		var goal:int=segment[1]
		if segment.size()==3:
			for k in 80:
				if absi(p.x-segment[2])<=1:break
				p.step(signi(segment[2]-p.x),false,false,1,surfaces)
		for k in 65:
			p.step(axis,k==0,false,1,surfaces)
			if p.grounded:break
		if not p.grounded or p.y!=goal:
			printerr("FAIL route ",id," expected ",goal," got ",p.x,",",p.y)
			failures+=1
			return
		for index in surfaces.size():
			var s:Dictionary=surfaces[index]
			if p.support_y==s.y and p.x>s.x_from and p.x<s.x_to:
				visited[Vector2i(id,index)]=true

func _initialize():
	route(0,100,[[0,-86]])
	route(0,540,[[0,-86]])
	route(1,160,[[0,-72],[0,-147]])
	route(1,480,[[0,-73],[0,-147]])
	route(2,196,[[0,-80],[1,-148]])
	route(2,444,[[0,-80],[-1,-148]])
	route(3,320,[[0,-94]])
	route(4,138,[[0,-74],[1,-101],[1,-135,263],[1,-86,388]])
	route(5,160,[[0,-68],[0,-148]])
	route(5,800,[[0,-68],[0,-148]])
	var total:=0
	for id in 6:
		var terrain:=Floors.for_map(id)
		total+=terrain.size()
		var p:=Body.new(32)
		p.right_wall=Floors.width_for(id)-32
		for n in ceili((p.right_wall-32)/3.):
			p.step(1,false,false,1,terrain)
			if not p.grounded or p.y!=0:failures+=1
		if p.x!=p.right_wall:failures+=1
	if total!=visited.size():failures+=1
	print("VERSUS_ROUTES ledges=",visited.size(),"/",total," failures=",failures)
	quit(int(failures>0))
