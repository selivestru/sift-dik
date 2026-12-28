extends SceneTree

# Снимок готовой пластины Стойкости из её шейдера. Поле рисует его под цифрой здоровья.
# Запускать с окном после изменения вида пластины в shaders/armor_plate.gdshader.
const HALF=Vector2(23.5,12.75)
const SCALE=6
# Сглаженная кромка остаётся за краем снимка, иначе сквозь неё видна полоса подложки.
const BLEED=.7

func _initialize():
	call_deferred("run")

func run():
	var port=SubViewport.new()
	port.size=Vector2i(HALF*2*SCALE)
	port.transparent_bg=true
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var view=ColorRect.new()
	view.size=HALF*2
	view.scale=Vector2.ONE*SCALE
	view.material=ShaderMaterial.new()
	view.material.shader=load("res://shaders/armor_plate.gdshader")
	# Прямоугольник больше пластины: его края шейдер гасит.
	view.position=-Vector2.ONE*20*SCALE
	view.size+=Vector2.ONE*40
	view.material.set_shader_parameter("mid",HALF+Vector2.ONE*20)
	view.material.set_shader_parameter("cell",Vector2.ZERO)
	view.material.set_shader_parameter("cell_half",HALF+Vector2.ONE*BLEED)
	port.add_child(view)
	for i in 4: await process_frame
	var image=port.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.save_png("res://art/frames/armor_plate.png")
	print("Пластина ",image.get_size())
	quit()
