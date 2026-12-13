extends SceneTree
const FX=preload("res://scripts/presentation/combat_fx.gd")
const FRAMES=preload("res://assets/characters/yanqiu/Yanqiu.tres")
func _initialize():
	call_deferred("run")
func run():
	assert(FRAMES.get_animation_names().size()==32)
	for anim in FRAMES.get_animation_names():
		assert(FRAMES.get_frame_count(anim)==4)
		for i in 4:
			var img=FRAMES.get_frame_texture(anim,i).get_image()
			var box=img.get_used_rect()
			assert(box.has_area() and box.position.x>0 and box.position.y>0 and box.end.x<96 and box.end.y<=66)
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
			stage.draw_texture(FRAMES.get_frame_texture("idle" if side==0 else "idle_left",0),Vector2(130+280*side,214))
	)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/yanqiu_wolf.png")
	print("ART_OK 128 + 16")
	quit()
