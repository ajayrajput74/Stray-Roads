extends Node3D
var car: Node3D
var vehicle: VehicleBody3D
var drive_started := false
var physics_wheels: Array[VehicleWheel3D] = []
var wheel_pivots: Array[Node3D] = []
var wheel_spinners: Array[Node3D] = []
var brake_lights: Array[StandardMaterial3D] = []
var cam: Camera3D
var speed := 0.0
var distance := 0.0
var offset := 0.0
var drive_position := Vector3.ZERO
var yaw := 0.0
var steering := 0.0
var velocity := Vector3.ZERO
var odometer := 0.0
var mode := 0
var hud: Label
var keys := {}
var zones := {}
var chunks := {}
var materials := {}
var rng := RandomNumberGenerator.new()
var terrain_lanes: Array[float] = [-220.0,-180.0,-150.0,-125.0,-100.0,-80.0,-60.0,-45.0,-32.0,-22.0,-15.0,-10.0,-6.0,0.0,6.0,10.0,15.0,22.0,32.0,45.0,60.0,80.0,100.0,125.0,150.0,180.0,220.0]
var terrain_noise := FastNoiseLite.new()
var detail_noise := FastNoiseLite.new()
var surface_materials := {}
func road_x(s: float) -> float:
	return 32.0*sin(s/145.0)+13.0*sin(s/57.0)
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
	env.environment.background_mode=Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color=Color("426f9b")
	sky_mat.sky_horizon_color=Color("c4d5df")
	sky_mat.ground_bottom_color=Color("52634d")
	sky_mat.ground_horizon_color=Color("b9c9cb")
	sky_mat.sun_angle_max=12.0
	sky.sky_material=sky_mat
	env.environment.sky=sky
	terrain_noise.seed=742
	terrain_noise.frequency=0.012
	terrain_noise.fractal_octaves=4
	detail_noise.seed=193
	detail_noise.frequency=0.09
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("d5e3f0")
	env.environment.ambient_light_energy=0.38
	add_child(env)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-48,-35,0)
	sun.light_energy=1.05
	sun.light_color=Color("fff0d8")
	sun.directional_shadow_max_distance=110.0
	sun.shadow_enabled=true
	env.environment.fog_enabled=true
	env.environment.fog_light_color=Color("a5c7dd")
	env.environment.fog_density=0.0018
	vehicle=VehicleBody3D.new()
	vehicle.mass=1350.0
	vehicle.freeze=true
	vehicle.brake=80.0
	vehicle.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	vehicle.center_of_mass=Vector3(0,-0.25,0)
	vehicle.continuous_cd=true
	vehicle.position=Vector3(0,0.95,0)
	vehicle.rotation.y=PI
	add_child(vehicle)
	var hull := CollisionShape3D.new()
	var hull_shape := BoxShape3D.new()
	hull_shape.size=Vector3(1.75,0.48,4.15)
	hull.shape=hull_shape
	vehicle.add_child(hull)
	hull.position.y=0.05
	car=Node3D.new()
	vehicle.add_child(car)
	car.position.y=-0.40
	car.rotation.y=PI
	make_car()
	for i in range(wheel_spinners.size()):
		var spin := wheel_spinners[i]
		var old_pivot := spin.get_parent() as Node3D
		var wheel := VehicleWheel3D.new()
		vehicle.add_child(wheel)
		wheel.position=Vector3(-old_pivot.position.x,0.0,-old_pivot.position.z)
		wheel.wheel_radius=0.37
		wheel.wheel_rest_length=0.20
		wheel.suspension_travel=0.25
		wheel.suspension_stiffness=35.0
		wheel.suspension_max_force=9000.0
		wheel.damping_compression=4.5
		wheel.damping_relaxation=5.0
		wheel.wheel_friction_slip=3.0
		wheel.use_as_steering=old_pivot.position.z<0
		wheel.use_as_traction=true
		spin.reparent(wheel,false)
		spin.rotation.y=PI
		physics_wheels.append(wheel)
		old_pivot.queue_free()
	wheel_pivots.clear()
	cam=Camera3D.new()
	add_child(cam)
	cam.current=true
	cam.far=950
	cam.fov=72.0
	cam.position=Vector3(0,3,8)
	make_ui()
	update_chunks()
func car_shell(parent: Node3D, sections: Array, color: Color, metallic: float):
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(sections.size()-1):
		var a: Array=sections[i]
		var b: Array=sections[i+1]
		for j in range(a.size()-1):
			quad(st,a[j],b[j],b[j+1],a[j+1],Color.WHITE,Color.WHITE,Color.WHITE,Color.WHITE)
	st.generate_normals()
	var n := MeshInstance3D.new()
	n.mesh=st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color=color
	m.metallic=metallic
	m.roughness=0.27
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	n.material_override=m
	parent.add_child(n)

func profile(z: float,w: float,low: float,high: float) -> Array:
	return [Vector3(-w*0.88,low,z),Vector3(-w,low+0.13,z),Vector3(-w*0.94,high-0.06,z),Vector3(-w*0.65,high,z),Vector3(w*0.65,high,z),Vector3(w*0.94,high-0.06,z),Vector3(w,low+0.13,z),Vector3(w*0.88,low,z)]

func car_detail(parent: Node3D,p: Vector3,size: Vector3,c: Color) -> MeshInstance3D:
	var n := block(parent,p,size,c)
	var mesh := n.mesh as BoxMesh
	mesh.subdivide_width=1
	return n

func make_car():
	var paint := Color("b52d18")
	var dark := Color("15191e")
	car_shell(car,[profile(-2.35,0.78,0.30,0.49),profile(-2.22,0.96,0.26,0.60),profile(-1.70,1.03,0.25,0.76),profile(-1.15,1.04,0.26,0.79),profile(-0.45,0.97,0.25,0.73),profile(0.40,0.99,0.25,0.75),profile(1.15,1.08,0.27,0.87),profile(1.85,1.07,0.29,0.89),profile(2.20,0.99,0.30,0.83),profile(2.29,0.88,0.35,0.72)],paint,0.52)
	car_shell(car,[profile(-1.10,0.76,0.76,0.80),profile(-0.72,0.72,0.77,1.04),profile(-0.30,0.65,0.78,1.23),profile(0.22,0.64,0.78,1.25),profile(0.68,0.68,0.79,1.15),profile(1.37,0.79,0.83,0.88)],Color("172733"),0.18)
	car_shell(car,[profile(-0.30,0.65,1.20,1.23),profile(0.22,0.64,1.22,1.25),profile(0.52,0.65,1.17,1.21)],paint,0.52)
	car_detail(car,Vector3(0,0.27,-2.23),Vector3(1.88,0.09,0.30),dark)
	car_detail(car,Vector3(0,0.37,2.25),Vector3(1.86,0.18,0.16),dark)
	car_detail(car,Vector3(0,0.62,2.28),Vector3(1.64,0.23,0.05),dark)
	car_detail(car,Vector3(0,0.53,2.32),Vector3(0.36,0.11,0.025),Color("dedbd0"))
	car_detail(car,Vector3(0,1.01,1.99),Vector3(1.95,0.065,0.32),dark)
	for side in [-1.0,1.0]:
		car_detail(car,Vector3(side*0.73,0.94,1.99),Vector3(0.10,0.16,0.12),dark)
		car_detail(car,Vector3(side*0.99,0.31,0),Vector3(0.15,0.13,2.35),dark)
		car_detail(car,Vector3(side*0.91,0.65,0.79),Vector3(0.09,0.24,0.60),dark)
		car_detail(car,Vector3(side*0.94,0.96,-0.55),Vector3(0.29,0.12,0.23),paint)
		var light := car_detail(car,Vector3(side*0.61,0.72,2.32),Vector3(0.61,0.055,0.025),Color("ff1920"))
		var lm := StandardMaterial3D.new()
		lm.albedo_color=Color("ff1920")
		lm.emission_enabled=true
		lm.emission=Color("ff1010")
		lm.emission_energy_multiplier=0.65
		light.material_override=lm
		brake_lights.append(lm)
		car_detail(car,Vector3(side*0.66,0.57,-2.30),Vector3(0.52,0.065,0.035),Color("e7f3ff"))
		for z in [-1.46,1.45]:
			var pivot := Node3D.new()
			car.add_child(pivot)
			pivot.position=Vector3(side*0.98,0.37,z)
			var spin := Node3D.new()
			pivot.add_child(spin)
			wheel_spinners.append(spin)
			if z<0: wheel_pivots.append(pivot)
			for rim in [false,true]:
				var wheel := MeshInstance3D.new()
				var cylinder := CylinderMesh.new()
				cylinder.top_radius=0.27 if rim else 0.37
				cylinder.bottom_radius=cylinder.top_radius
				cylinder.height=0.035 if rim else 0.31
				cylinder.radial_segments=40
				wheel.mesh=cylinder
				wheel.material_override=mat(Color("30343b") if rim else Color("111216"))
				spin.add_child(wheel)
				wheel.position.x=side*0.16 if rim else 0.0
				wheel.rotation_degrees.z=90
			for j in range(10):
				var angle := float(j)*TAU/10.0
				var spoke := car_detail(spin,Vector3(side*0.185,sin(angle)*0.14,cos(angle)*0.14),Vector3(0.025,0.045,0.24),Color("a5aab0"))
				spoke.rotation.x=-angle
			car_detail(spin,Vector3(side*0.20,0,0),Vector3(0.035,0.10,0.10),dark)

func height_at(x: float, z: float) -> float:
	var d := absf(x-road_x(-z))
	var rise := smoothstep(6.0,65.0,d)
	var ridge := smoothstep(35.0,155.0,d)
	var n := terrain_noise.get_noise_2d(x,z)
	var detail := detail_noise.get_noise_2d(x,z)
	return -0.12+rise*(3.0+n*12.0+detail*1.6)+ridge*(38.0+45.0*n+14.0*sin(z*0.012+x*0.024))

func ground_contact(x: float,z: float) -> float:
	var s := -z
	var start := floorf(s/4.0)*4.0
	var t := (s-start)/4.0
	var center := lerpf(road_x(start),road_x(start+4.0),t)
	var lateral := x-center
	if absf(lateral)<=4.5: return 0.035
	if absf(lateral)<=5.4: return 0.015
	for i in range(terrain_lanes.size()-1):
		var l := terrain_lanes[i]
		var r := terrain_lanes[i+1]
		if lateral<l or lateral>r: continue
		var u := (lateral-l)/(r-l)
		var a := height_at(road_x(start)+l,-start)
		var b := height_at(road_x(start)+r,-start)
		var c := height_at(road_x(start+4.0)+r,-start-4.0)
		var d := height_at(road_x(start+4.0)+l,-start-4.0)
		if u>=t: return a+(b-a)*u+(c-b)*t
		return a+(d-a)*t+(c-d)*u
	return height_at(x,z)

func surface_mat(kind: String) -> StandardMaterial3D:
	if surface_materials.has(kind): return surface_materials[kind]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.roughness=0.95
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if kind=="road" and ResourceLoader.exists("res://assets/asphalt_color.jpg"):
		m.albedo_texture=load("res://assets/asphalt_color.jpg") as Texture2D
		m.normal_enabled=true
		m.normal_texture=load("res://assets/asphalt_normal.jpg") as Texture2D
		m.roughness_texture=load("res://assets/asphalt_rough.jpg") as Texture2D
	elif kind=="road" or kind=="ground":
		var image := Image.create(128,128,false,Image.FORMAT_RGB8)
		var r := RandomNumberGenerator.new()
		r.seed=55 if kind=="road" else 89
		for y in range(128):
			for x in range(128):
				var v := r.randf_range(0.58,1.0)
				if kind=="ground": v=clampf(v+detail_noise.get_noise_2d(float(x)*2.0,float(y)*2.0)*0.3,0.25,1.0)
				image.set_pixel(x,y,Color(v,v,v))
		image.generate_mipmaps()
		m.albedo_texture=ImageTexture.create_from_image(image)
	surface_materials[kind]=m
	return m

func vertex(st: SurfaceTool, p: Vector3, c: Color):
	st.set_color(c)
	st.set_uv(Vector2(p.x,p.z)*0.45)
	st.add_vertex(p)

func quad(st: SurfaceTool, a: Vector3,b: Vector3,c: Vector3,d: Vector3, ca: Color,cb: Color,cc: Color,cd: Color):
	vertex(st,a,ca)
	vertex(st,b,cb)
	vertex(st,c,cc)
	vertex(st,a,ca)
	vertex(st,c,cc)
	vertex(st,d,cd)

func finish_surface(root: Node3D, st: SurfaceTool, kind: String):
	st.generate_normals()
	var n := MeshInstance3D.new()
	n.mesh=st.commit()
	n.material_override=surface_mat(kind)
	root.add_child(n)
	if kind=="ground" or kind=="road":
		n.create_trimesh_collision()
		var body := n.get_child(n.get_child_count()-1) as StaticBody3D
		var collider := body.get_child(0) as CollisionShape3D
		var concave := collider.shape as ConcavePolygonShape3D
		concave.backface_collision=true

func ground_color(p: Vector3) -> Color:
	var n := detail_noise.get_noise_2d(p.x,p.z)
	var c := Color("293b22").lerp(Color("687745"),clampf(0.5+n,0.0,1.0))
	return c.lerp(Color("62645d"),smoothstep(18.0,45.0,p.y))

func road_point(s: float, lateral: float, y: float) -> Vector3:
	return Vector3(road_x(s)+lateral,y,-s)

func strip(st: SurfaceTool,s: float,e: float,l: float,r: float,y: float,c: Color):
	quad(st,road_point(s,l,y),road_point(s,r,y),road_point(e,r,y),road_point(e,l,y),c,c,c,c)

var pine_asset: PackedScene
var pine_checked := false

func pine(root: Node3D,p: Vector3,h: float):
	if not pine_checked:
		pine_checked=true
		if ResourceLoader.exists("res://assets/pine.glb"):
			pine_asset=load("res://assets/pine.glb") as PackedScene
	if pine_asset != null:
		var model := pine_asset.instantiate() as Node3D
		root.add_child(model)
		model.position=p
		model.scale=Vector3.ONE*(h/1.89)
		model.rotation.y=rng.randf_range(0.0,TAU)
		var body := StaticBody3D.new()
		root.add_child(body)
		body.position=p+Vector3.UP*h*0.4
		var shape := CollisionShape3D.new()
		var cylinder := CylinderShape3D.new()
		cylinder.radius=h*0.045
		cylinder.height=h*0.8
		shape.shape=cylinder
		body.add_child(shape)
		return
	var trunk := MeshInstance3D.new()
	var bark := CylinderMesh.new()
	bark.top_radius=h*0.012
	bark.bottom_radius=h*0.045
	bark.height=h*0.88
	bark.radial_segments=7
	trunk.mesh=bark
	trunk.material_override=mat(Color("594333"))
	root.add_child(trunk)
	trunk.position=p+Vector3(0,h*0.44,0)
	var body := StaticBody3D.new()
	root.add_child(body)
	body.position=trunk.position
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius=h*0.045
	cylinder.height=h*0.88
	shape.shape=cylinder
	body.add_child(shape)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tier in range(9):
		var level := float(tier)/9.0
		var y := h*(0.22+level*0.75)
		var radius := h*0.29*(1.0-level)
		for branch in range(11):
			var angle := float(branch)*TAU/11.0+float(tier)*2.4
			var direction := Vector3(cos(angle),0,sin(angle))
			var across := Vector3(-direction.z,0,direction.x)
			var base := Vector3(0,y+h*0.10,0)
			var tip := direction*radius*rng.randf_range(0.78,1.15)+Vector3(0,y-h*0.035,0)
			var middle := base.lerp(tip,0.57)
			var width := radius*0.24
			var col := Color("173b27").lerp(Color("63834a"),rng.randf_range(0.1,0.8))
			quad(st,base,middle+across*width,tip,middle-across*width,col,col,col,col)
			quad(st,base,middle+Vector3.UP*width,tip,middle-Vector3.UP*width,col,col,col,col)
	finish_surface(root,st,"foliage")
	var foliage := root.get_child(root.get_child_count()-1) as MeshInstance3D
	foliage.position=p

func make_chunk(index: int):
	var root := Node3D.new()
	add_child(root)
	chunks[index]=root
	rng.seed=index+100000
	var start := float(index*80)
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lanes := terrain_lanes
	for i in range(20):
		var s := start+i*4.0
		for j in range(lanes.size()-1):
			var a := road_point(s,lanes[j],0)
			var b := road_point(s,lanes[j+1],0)
			var c := road_point(s+4,lanes[j+1],0)
			var d := road_point(s+4,lanes[j],0)
			a.y=height_at(a.x,a.z)
			b.y=height_at(b.x,b.z)
			c.y=height_at(c.x,c.z)
			d.y=height_at(d.x,d.z)
			quad(ground,a,b,c,d,ground_color(a),ground_color(b),ground_color(c),ground_color(d))
	finish_surface(root,ground,"ground")
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(40):
		var s := start+i*2.0
		strip(road,s,s+2,-5.4,5.4,0.015,Color("77766c"))
		strip(road,s,s+2,-4.5,4.5,0.035,Color("b0b0b0") if ResourceLoader.exists("res://assets/asphalt_color.jpg") else Color("35383b"))
		for side in [-1.0,1.0]:
			strip(paint,s,s+2,side*4.18-0.055,side*4.18+0.055,0.05,Color("e9e8d9"))
		if i%4<2:
			strip(paint,s,s+2,-0.065,0.065,0.05,Color("e8dfc4"))
	finish_surface(root,road,"road")
	finish_surface(root,paint,"paint")
	for side in [-1.0,1.0]:
		for i in range(15):
			var s := start+rng.randf_range(0,80)
			var x: float = road_x(s)+float(side)*rng.randf_range(9,90)
			var z := -s
			pine(root,Vector3(x,height_at(x,z),z),rng.randf_range(3.8,9.0))
		for i in range(9):
			var s := start+rng.randf_range(0,80)
			var x: float = road_x(s)+float(side)*rng.randf_range(6,30)
			var rock := MeshInstance3D.new()
			var mesh := SphereMesh.new()
			mesh.radial_segments=7
			mesh.rings=4
			rock.mesh=mesh
			rock.material_override=mat(Color("74766a"))
			root.add_child(rock)
			rock.position=Vector3(x,height_at(x,-s),-s)
			rock.scale=Vector3(rng.randf_range(0.5,1.8),rng.randf_range(0.3,0.9),rng.randf_range(0.5,1.5))
			rock.create_trimesh_collision()
func update_chunks():
	var k := int(floor(distance/80))
	for j in range(k-4,k+7):
		if not chunks.has(j): make_chunk(j)
	for j in chunks.keys():
		if j<k-4 or j>k+6:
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
	hud.add_theme_font_size_override("font_size",23)
	hud.add_theme_color_override("font_shadow_color",Color(0,0,0,0.8))
	hud.add_theme_constant_override("shadow_offset_x",2)
	hud.add_theme_constant_override("shadow_offset_y",2)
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
	b.text={"LEFT":"◀","RIGHT":"▶","BRAKE":"BRAKE","GAS":"ACCEL"}.get(caption,caption)
	var style := StyleBoxFlat.new()
	style.bg_color=Color(0.04,0.07,0.10,0.48)
	style.set_corner_radius_all(18)
	style.set_border_width_all(1)
	style.border_color=Color(1,1,1,0.35)
	b.add_theme_stylebox_override("normal",style)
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
	steering=move_toward(steering,turn,dt*3.5)
	if not drive_started and gas:
		drive_started=true
		vehicle.freeze=false
	if not drive_started:
		vehicle.linear_velocity=Vector3.ZERO
		vehicle.angular_velocity=Vector3.ZERO
	speed=Vector2(vehicle.linear_velocity.x,vehicle.linear_velocity.z).length()
	var offroad := absf(vehicle.position.x-road_x(-vehicle.position.z))>4.5
	vehicle.steering=-steering*lerpf(0.48,0.10,clampf(speed/38.0,0.0,1.0))
	vehicle.engine_force=2200.0 if gas and speed<48.0 else 0.0
	vehicle.brake=80.0 if stop or not drive_started else (12.0 if not gas else 0.0)
	for wheel in physics_wheels:
		wheel.wheel_friction_slip=1.6 if offroad else 3.0
	for light in brake_lights:
		light.emission_energy_multiplier=2.8 if stop else 0.65
	odometer+=speed*dt
	distance=-vehicle.position.z
	if vehicle.position.y < ground_contact(vehicle.position.x,vehicle.position.z)-0.15 or absf(vehicle.position.x-road_x(distance))>210.0 or (vehicle.global_basis.y.y<0.15 and speed<1.0):
		vehicle.global_transform=Transform3D(Basis(Vector3.UP,PI),Vector3(road_x(distance),1.2,-distance))
		vehicle.linear_velocity=Vector3.ZERO
		vehicle.angular_velocity=Vector3.ZERO
	var basis := Basis(Vector3.UP,car.global_rotation.y)
	var target := car.global_position+basis*Vector3(0,3.1,7.5)
	if mode==1: target=car.global_position+basis*Vector3(0,1.65,-0.55)
	if mode==2: target=car.global_position+basis*Vector3(0,1.15,-2.2)
	target.y=maxf(target.y,ground_contact(target.x,target.z)+1.1)
	cam.position=cam.position.lerp(target,minf(1.0,dt*10.0))
	cam.position.y=maxf(cam.position.y,ground_contact(cam.position.x,cam.position.z)+0.9)
	cam.look_at(car.global_position+basis*Vector3(0,1.2,-18),Vector3.UP)
	hud.text="STRAY ROADS   |   %03d km/h\n%.2f km" % [int(speed*3.6),odometer/1000]
	update_chunks()
