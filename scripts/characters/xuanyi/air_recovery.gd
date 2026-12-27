extends RefCounted
## Draw a planted recovery after the air strike. No pose history is advanced by drawing.
## Entries choose a real wrist and body, then hinge the fan about the same grip.
const REBOUND := [
	[&"rise",6,31., "half",.48],
	[&"rise",5,35., "half",.31],
	[&"rise",5,32., "closed",1.],
	[&"rise",6,24., "closed",1.],
	[&"idle",0,11., "closed",1.],
	[&"idle",2,-10., "half",.39],
	[&"idle",4,-30., "half",.76],
	[&"idle",7,-49., "open",.67],
]
const AIR_SOLE := [108,106,105,106,93,94,95,96,97,110,109,109,117]

static func sample(art,p,clips:Dictionary)->void:
	if art.fan_landing>=0 and p.grounded:
		var row:Array=REBOUND[art.fan_landing]
		if art.fan_low and art.fan_landing<2:
			row=[&"rise",6 if art.fan_landing==0 else 5,87. if art.fan_landing==0 else 54.,"closed",1.]
		art.clip=row[0]
		art.frame=row[1]
		art.current=clips[String(row[0])][row[1]].duplicate()
		art.current.angle=row[2]
		art.current.fan=row[3]
		art.current.fan_width=row[4]
		return
	if art.clip!=&"air" or p.state!=p.State.ATTACK or p.move!=6:return
	var left:=int(p.moves[6].end)-int(p.age)
	# A lower jump can touch down while the swing is still active. Keep the
	# striking silhouette and align the toes instead of hiding the live strike.
	art.current=art.current.duplicate()
	if p.grounded:
		art.current.anchor=[96,AIR_SOLE[art.frame]]
	if left>=8 and left<=12:
		var i:=12-left
		art.current.angle=[59.,54.,44.,34.,28.][i]
		art.current.fan=["open","open","open","half","half"][i]
		art.current.fan_width=[1.,.88,.74,.90,.66][i]
