extends SceneTree
const FX=preload("res://scripts/presentation/combat_fx.gd")
const FRAMES=preload("res://assets/characters/yanqiu/Yanqiu.tres")
func _initialize():
	call_deferred("run")
func check_skip():
	const Motion = preload("res://scripts/characters/yanqiu/motion.gd")
	const Fighter = preload("res://scripts/combat/fighter.gd")
	var p = Fighter.new(150)
	p.select(3)
	p.moving = true
	for side in [1,-1]:
		var motion = Motion.new()
		p.visual_facing = side
		for i in 6:
			motion.advance(p)
			assert(motion.clip == &"start")
		for tick in 73:
			motion.advance(p)
			assert(motion.frame == (tick/2)%36)
			assert(motion.pivot() == Vector2(48,98))
			assert(p.grounded and p.y == 0 and p.x == 150)
			if tick == 46: assert(motion.skip_height() == 28)
		for tick in 46: motion.advance(p)
		p.visual_facing = -side
		for tick in 6:
			motion.advance(p)
			assert(motion.clip == &"turn" and motion.skip_height() == 0)
		for tick in 12: motion.advance(p)
		p.moving = false
		motion.advance(p)
		assert(motion.clip == &"stop")
		for tick in 6: motion.advance(p)
		assert(motion.clip == &"idle")
		p.moving = true
	for state in [Fighter.State.GUARD,Fighter.State.STUN,Fighter.State.DASH,Fighter.State.ATTACK]:
		var motion = Motion.new()
		p.state = Fighter.State.FREE
		for tick in 53: motion.advance(p)
		assert(motion.skip_height() == 28)
		p.state = state
		p.move = 1
		motion.advance(p)
		assert(motion.clip != &"run" and motion.skip_height() == 0)

func run():
	check_skip()
	assert(FRAMES.get_animation_names().size()==54)
	var total := 0
	for anim in FRAMES.get_animation_names():
		var count = FRAMES.get_frame_count(anim)
		total += count
		var seen := {}
		for i in count:
			var img=FRAMES.get_frame_texture(anim,i).get_image()
			var box=img.get_used_rect()
			assert(box.has_area() and box.position.x>0 and box.position.y>0 and box.end.x<96 and box.end.y<=98)
			var fingerprint = hash(img.get_data())
			assert(not seen.has(fingerprint))
			seen[fingerprint]=true
	assert(total==692)
	var wolf=FX.WOLF_ATLAS.get_image()
	for i in 16:
		var tile=wolf.get_region(Rect2i(i%4*88,i/4*48,88,48))
		var rect=tile.get_used_rect()
		assert(rect.has_area() and rect.end.y==44 and rect.end.x<=77)
	assert(FX.wolf_frame(0,11)==10)
	var stage=Node2D.new()
	stage.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(stage)
	stage.draw.connect(func():
		stage.draw_rect(Rect2(0,0,640,360),Color("39374f"))
		for side in 2:
			FX.wolf(stage,{x=250+140*side,age=20,attack=11,face=1-2*side,hp=30,count=1})
			stage.draw_texture(FRAMES.get_frame_texture("idle" if side==0 else "idle_left",0),Vector2(130+280*side,182))
	)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/yanqiu_wolf.png")
	print("ART_OK 692 + 16")
	quit()
