extends RefCounted
# Each pair gives a drawn frame and its exposure in tenths of a second.
const CYCLES={
	host=[[0,7],[1,2],[2,4],[3,2],[2,5],[3,3],[0,8]],
	guest=[[0,14],[1,3],[2,2],[3,2],[4,4],[5,6],[4,3],[3,2],[2,3],[1,3],[0,8]],
	trader=[[0,10],[1,2],[2,2],[3,2],[4,2],[5,7],[4,2],[3,2],[2,2],[1,3],[0,6]],
	child=[[0,7],[1,2],[2,2],[3,2],[4,3],[5,4],[4,2],[5,3],[3,2],[2,2],[1,2]],
	monk=[[0,35],[1,3],[2,2],[3,2],[4,2],[5,10],[4,2],[3,2],[2,3],[1,4],[0,16]]
}
const GREET={
	host=[[3,1],[4,2],[5,6],[4,7]],
	guest=[[2,2],[1,2],[0,12]],
	trader=[[1,2],[2,2],[3,2],[4,2],[5,6],[4,2],[3,1],[2,2],[1,2],[0,6]],
	child=[[2,2],[3,2],[4,3],[5,6],[4,2],[5,3]],
	monk=[[1,2],[2,2],[3,2],[4,2],[5,7],[4,2],[3,2],[2,2],[1,3],[0,5]]
}
var residents={}
func reset():
	residents.clear()

static func sample(seq:Array,seconds:float,loop:bool)->int:
	var duration=0
	for pair in seq:duration+=pair[1]
	var tick=maxi(0,floori(seconds*10.))
	if loop:tick%=duration
	for pair in seq:
		if tick<pair[1]:return pair[0]
		tick-=pair[1]
	return seq.back()[0]

func paint(c:CanvasItem,id:String,t:float,pos:Vector2,distance:float):
	if not residents.has(id):
		residents[id]={sheet=load("res://assets/inn/npc/"+id+".webp"),close=false,since=t,face=1 if distance>0 else -1}
	var npc=residents[id]
	if absf(distance)>38:npc.face=1 if distance>0 else -1
	if not npc.close and absf(distance)<82:
		npc.since=t
		npc.close=true
	elif npc.close and absf(distance)>112:
		npc.since=t
		npc.close=false
	var elapsed:float=t-npc.since
	var reacting:bool=npc.close and elapsed<3.0
	var frame=sample(GREET[id],elapsed,false) if reacting else sample(CYCLES[id],elapsed-3.0 if npc.close else elapsed,true)
	# Keep the back lane fixed. Only turn around after the player has passed.
	var side=1. if id in ["host","trader","monk"] else -1.
	var x=roundf(pos.x+side*6.)
	var feet=Vector2(x,pos.y)
	c.draw_set_transform(feet,0,Vector2(1,.21))
	c.draw_circle(Vector2.ZERO,12 if id=="child" else 17,Color("160e20a0"))
	c.draw_set_transform(feet,0,Vector2(npc.face,1))
	c.draw_texture_rect_region(npc.sheet,Rect2(-32,-62,64,64),Rect2(frame*64,0,64,64))
	c.draw_set_transform(Vector2.ZERO)
