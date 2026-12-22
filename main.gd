extends Node3D
var car: Node3D
var cam: Camera3D
var speed := 0.0
var distance := 0.0
var offset := 0.0
var mode := 0
var hud: Label
var keys := {}
var zones := {}
var chunks := {}
var materials := {}
var rng := RandomNumberGenerator.new()
func road_x(s: float) -> float:
	return 22.0*sin(s/100.0)+9.0*sin(s/43.0)
func mat(c: Color) -> StandardMaterial3D:
	if materials.has(c): return materials[c]
	var m := StandardMaterial3D.new()
	m.albedo_color=c
	materials[c]=m
	return m
func block(parent: Node3D,p: Vector3,dimensions: Vector3,c: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size=dimensions
	n.mesh=b
	n.material_override=mat(c)
	parent.add_child(n)
	n.position=p
	return n
func _ready():
	var env := WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("a5c7dd")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("d5e3f0")
	env.environment.ambient_light_energy=0.8
	add_child(env)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-48,-35,0)
	sun.light_energy=1.1
	sun.shadow_enabled=true
	env.environment.fog_enabled=true
	env.environment.fog_light_color=Color("a5c7dd")
	env.environment.fog_density=0.003
	car=Node3D.new()
	add_child(car)
	block(car,Vector3(0,0.55,0),Vector3(1.85,0.48,4.2),Color("536e68"))
	block(car,Vector3(0,0.85,-1.25),Vector3(1.78,0.18,1.5),Color("78958c"))
	block(car,Vector3(0,0.83,1.45),Vector3(1.8,0.22,1.1),Color("78958c"))
	block(car,Vector3(0,1.12,0.15),Vector3(1.48,0.55,1.9),Color("243b50"))
	for x in [-0.96,0.96]:
		for z in [-1.3,1.3]:
			var wheel := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius=0.36
			cylinder.bottom_radius=0.36
			cylinder.height=0.24
			wheel.mesh=cylinder
			wheel.material_override=mat(Color("17191d"))
			car.add_child(wheel)
			wheel.position=Vector3(x,0.36,z)
			wheel.rotation_degrees.z=90
	for x in [-0.65,0.65]:
		block(car,Vector3(x,0.72,2.12),Vector3(0.4,0.17,0.06),Color("ff4545"))
	cam=Camera3D.new()
	add_child(cam)
	cam.current=true
	cam.far=650
	cam.position=Vector3(0,3,8)
	make_ui()
	update_chunks()
func make_chunk(index: int):
	var root := Node3D.new()
	add_child(root)
	chunks[index]=root
	rng.seed=index+100000
	for i in range(20):
		var s := float(index*80+i*4)
		var a := Vector3(road_x(s),0,-s)
		var b := Vector3(road_x(s+4),0,-s-4)
		var center := (a+b)/2
		var road := block(root,center,Vector3(9,0.12,a.distance_to(b)+0.25),Color("353a40"))
		road.rotation.y=atan2(a.x-b.x,a.z-b.z)
		var stripe := block(root,center+Vector3(0,0.075,0),Vector3(0.12,0.02,2.0),Color("f4e5b2"))
		stripe.rotation.y=road.rotation.y
		block(root,Vector3(center.x,-0.45,center.z),Vector3(260,0.7,4.1),Color("71845a"))
		for side in [-1,1]:
			var edge := block(root,center+Vector3(side*4.2,0.075,0),Vector3(0.12,0.02,a.distance_to(b)),Color("e5e4da"))
			edge.rotation.y=road.rotation.y
			edge.position=center+road.transform.basis*Vector3(side*4.2,0.075,0)
			if i%3!=0: continue
			var p := center+Vector3(side*rng.randf_range(9,25),0,0)
			block(root,p+Vector3(0,1,0),Vector3(0.4,2,0.4),Color("67503a"))
			var tree := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius=0
			cone.bottom_radius=1.5
			cone.height=4.5
			cone.radial_segments=7
			tree.mesh=cone
			tree.material_override=mat(Color("365d43"))
			root.add_child(tree)
			tree.position=p+Vector3(0,3.5,0)
	for side in [-1,1]:
		var hill := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius=4
		cone.bottom_radius=45
		cone.height=rng.randf_range(30,70)
		cone.radial_segments=7
		hill.mesh=cone
		hill.material_override=mat(Color("65766c"))
		root.add_child(hill)
		hill.position=Vector3(side*75,cone.height/2-3,-index*80-40)
func update_chunks():
	var k := int(floor(distance/80))
	for j in range(k-1,k+5):
		if not chunks.has(j): make_chunk(j)
	for j in chunks.keys():
		if j<k-1 or j>k+4:
			chunks[j].queue_free()
			chunks.erase(j)
func make_ui():
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud=Label.new()
	ui.add_child(hud)
	hud.position=Vector2(24,18)
	hud.add_theme_font_size_override("font_size",26)
	var left := HBoxContainer.new()
	ui.add_child(left)
	left.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	left.offset_top=-105
	left.offset_left=24
	var right := HBoxContainer.new()
	ui.add_child(right)
	right.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	right.offset_left=-250
	right.offset_top=-105
	add_hold(left,"LEFT")
	add_hold(left,"RIGHT")
	add_hold(right,"BRAKE")
	add_hold(right,"GAS")
	var camera := Button.new()
	ui.add_child(camera)
	camera.text="CAMERA"
	camera.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	camera.offset_left=-145
	camera.offset_right=-20
	camera.offset_top=20
	camera.offset_bottom=65
	camera.pressed.connect(func(): mode=(mode+1)%3)
func add_hold(parent: Control, caption: String):
	var b := Button.new()
	parent.add_child(b)
	b.text=caption
	b.custom_minimum_size=Vector2(105,80)
	b.add_theme_font_size_override("font_size",22)
	zones[caption]=b
	b.button_down.connect(func(): keys[caption]=true)
	b.button_up.connect(func(): keys.erase(caption))
var fingers := {}
func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			for caption in zones:
				if zones[caption].get_global_rect().has_point(event.position):
					fingers[event.index]=caption
		else:
			fingers.erase(event.index)
func held(caption: String) -> bool:
	return keys.has(caption) or fingers.values().has(caption)
func _physics_process(dt: float):
	var gas := held("GAS") or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	var stop := held("BRAKE") or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	var turn := 0.0
	if held("LEFT") or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): turn=-1
	if held("RIGHT") or Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): turn=1
	speed=clampf(speed+(8.0 if gas else -2.0)*dt-(20.0 if stop else 0.0)*dt,0,38)
	offset=clampf(offset+turn*speed*0.23*dt,-7,7)
	if abs(offset)>3.8: speed=move_toward(speed,8,10*dt)
	distance+=speed*dt
	car.position=Vector3(road_x(distance)+offset,0.08,-distance)
	var heading := atan2(road_x(distance)-road_x(distance+2),2.0)
	car.rotation.y=heading-turn*0.15
	var basis := car.transform.basis
	var target := car.position+basis*Vector3(0,3.1,7.5)
	if mode==1: target=car.position+basis*Vector3(0,1.65,-0.55)
	if mode==2: target=car.position+basis*Vector3(0,1.15,-2.2)
	cam.position=cam.position.lerp(target,minf(1,dt*10))
	cam.look_at(car.position+basis*Vector3(0,1.2,-18),Vector3.UP)
	hud.text="STRAY ROADS   |   %03d km/h\n%.2f km" % [int(speed*3.6),distance/1000]
	update_chunks()
