extends RefCounted

# A small cutout rig in kitchen units. Soles, wrists and the basket have
# independent targets. All original portrait coordinates are in source pixels.
const UNIFORMS = preload("res://characters/sprites/uniforms.svg")
const STUDENT = preload("res://characters/sprites/student_walk.png")
const MENTOR = preload("res://characters/sprites/mentor.png")
const COLLEAGUE = preload("res://characters/sprites/colleague.png")
const Load = preload("res://ui/props.gd")
const Staff = preload("res://characters/kitchen_staff.gd")
static var STUDENT_FACE := PackedVector2Array([
	Vector2(0,0), Vector2(1030,0), Vector2(1030,767), Vector2(605,767),
	Vector2(591,760), Vector2(561,771), Vector2(509,771), Vector2(465,758),
	Vector2(447,787), Vector2(414,797), Vector2(0,797)])
static var MENTOR_FACE := PackedVector2Array([
	Vector2(0,0), Vector2(159,0), Vector2(159,129), Vector2(120,129),
	Vector2(109,141), Vector2(91,146), Vector2(70,144), Vector2(55,136),
	Vector2(47,132), Vector2(0,117)])
static var COLLEAGUE_FACE := PackedVector2Array([
	Vector2(0,0), Vector2(984,0), Vector2(984,564), Vector2(755,564),
	Vector2(678,635), Vector2(571,650), Vector2(493,651), Vector2(444,639),
	Vector2(430,675), Vector2(366,704), Vector2(0,704)])
static var HAT := PackedVector2Array([
	Vector2(0,0), Vector2(1030,0), Vector2(1030,382), Vector2(633,382),
	Vector2(657,413), Vector2(598,405), Vector2(519,412), Vector2(433,452),
	Vector2(338,512), Vector2(263,586), Vector2(0,564)])
static var DILL := PackedVector2Array([
	Vector2(740,568), Vector2(984,568), Vector2(984,786), Vector2(941,804),
	Vector2(755,875), Vector2(577,845), Vector2(544,792), Vector2(577,781),
	Vector2(550,745), Vector2(615,719)])
static var WHITE := PackedColorArray([Color.WHITE])

var id: String
var back := false
var _away := false
var turn := -1.0
var turn_start := 1
var first_kitchen := false
var basket_time := 2.0
var parcel := ""
var morning_art: RefCounted
var pointing := false
var spoon_hand := Vector2.INF
var produce := []
var lift_dill := -1.0
var washing := false
var work_phase := 0.0
var phase := 0.0
var amount := 0.0
var _heading := Vector2.RIGHT
var _previous := Vector2.INF
var _base: Transform2D
var _body: Vector2
var _ui: Control
var _hand_off := 0.0
var _basket: Vector2

func _init(who: String) -> void:
	id = who

# The dialogue bust uses the very same face, neck, sleeves and apron as
# the walking rig. Place the waist just above the lower edge of the frame.
static func portrait(h, role: String, rect: Rect2) -> void:
	if h.measuring:
		return
	var actor := new(role)
	var scale := minf(rect.size.x/90,rect.size.y/140)
	var feet := Vector2(rect.get_center().x,rect.end.y+scale*19)
	actor._ui = h
	actor._base = Transform2D(0.0,Vector2.ONE*scale,0.0,feet)
	actor._hand_off = 1.0
	actor._torso()
	actor._head()
	h.draw_set_transform(Vector2.ZERO)

static func receiving(h, rect: Rect2) -> void:
	if h.measuring:
		return
	var actor := new("mentor")
	var scale := minf(rect.size.x/108.0,rect.size.y/156.0)
	actor.parcel = "soup"
	actor._ui = h
	actor._base = Transform2D(0.0,Vector2.ONE*scale,0.0,rect.get_center()+Vector2(0,68)*scale)
	actor._torso()
	actor._head()
	actor._load()
	h.draw_set_transform(Vector2.ZERO)

func reset() -> void:
	_previous = Vector2.INF
	_away = false
	amount = 0.0
	phase = 0.0

func advance(feet: Vector2, facing: int, elapsed: float) -> void:
	# Measure the *rendered* displacement after path following, including detours.
	# A restored checkpoint or a long frame never plays a catch-up animation.
	var shift := feet - _previous
	_previous = feet
	if parcel!="" and id=="student":
		if shift.is_finite() and shift.length_squared()>.00001:
			_away = shift.normalized().y<-.70 and shift.length()<64
		back = _away
	else:
		_away = false
	if not shift.is_finite() or shift.length() > 64.0 or (back and not _away):
		amount = 0.0
		phase = 0.0
	elif shift.length_squared() > 0.00001:
		_heading = shift.normalized() * Vector2(facing,1)
		phase = fposmod(phase + shift.length() / _cycle(), 1.0)
		amount = minf(1.0,amount + shift.length()/6.0)
	else:
		amount = move_toward(amount,0.0,elapsed*8.0)
		if amount == 0.0:
			phase = 0.0

func _cycle() -> float:
	var length := 80.0 if id == "student" else (56.0 if id == "colleague" else 48.0)
	return lerpf(length,44.0,absf(_heading.y))

func draw(ui: Control, feet: Vector2, facing: int, factor := 1.0) -> void:
	_ui = ui
	_base = Transform2D(0.0, Vector2(factor*facing,factor), 0.0, feet)
	_hand_off = smoothstep(0.0,Staff.SET_DOWN,basket_time)
	_body = Vector2(sin(phase*TAU)*1.3, -3.0*pow(sin(phase*TAU),2.0))*amount
	_basket = (_body + Vector2(23,-56)).lerp(_base.affine_inverse() * Vector2(347,389),_hand_off)
	_leg(1)
	_leg(-1)
	if turn>=0.0:
		# Lead with the eyes, then pivot the shoulders over planted feet.
		var target := _base
		var progress := smoothstep(.1,.82,turn)
		_base.origin.x += facing*lerpf(-4.0,3.0,progress)
		if turn<.46 and turn_start!=facing:
			_base.x *= -1
		_torso()
		_base = target
		_base.origin.x += facing*lerpf(-4.0,5.0,smoothstep(.04,.67,turn))
		_base.origin.y += sin(turn*PI)*3.0
		_base.x = _base.x.rotated(facing*sin(turn*PI)*.09)
		_base.y = _base.y.rotated(facing*sin(turn*PI)*.09)
		if turn<.31 and turn_start!=facing:
			_base.x *= -1
		_head()
	else:
		_torso()
		_head()
	if not _away:
		_load()
	ui.draw_set_transform(Vector2.ZERO)
	_ui = null

func _torso() -> void:
	_arm(1)
	if back:
		_arm(-1)
	if _away:
		# Show both grips beyond the elbows. The shoulders occlude
		# the middle, while the near edge of the dish clears one sleeve.
		_load()
	var tile := 3 if back else ["student","mentor","colleague"].find(id)
	_piece(Rect2(80*tile,0,80,80), _body-Vector2(0,85), Vector2(40,0))
	if id == "colleague" and _hand_off < 1.0:
		_crate()
	if not back:
		_arm(-1)

func _load() -> void:
	var ui := _ui
	if parcel!="":
		# Use the same wrist anchors on the far and near sides of the handles.
		var center := _base * _load_center()
		ui.draw_set_transform(center)
		if parcel=="morning":
			morning_art.parcel(ui,Rect2(-27,-27,54,47))
		elif parcel=="basket":
			Load.basket(ui,Rect2(-25,-29,50,51),produce)
		elif parcel=="soup":
			Load.soup_tray(ui,center,_soup_scale())
		for side in [-1,1]:
			_piece(Rect2(136,80,24,22),_grip(side),Vector2(12,11),0,Vector2(-side*.92,1))

func _piece(tile: Rect2, pos: Vector2, pivot: Vector2, angle := 0.0,
		size := Vector2.ONE, color := Color.WHITE) -> void:
	_ui.draw_set_transform_matrix(_base * Transform2D(angle,size,0,pos))
	_ui.draw_texture_rect_region(UNIFORMS,Rect2(-pivot,tile.size),
		Rect2(tile.position*5,tile.size*5),color)

func _portrait(texture: Texture2D, shape: PackedVector2Array, origin: Vector2,
		factor: float, offset: Vector2, alpha := 1.0) -> void:
	var pose := Transform2D(0.0,Vector2.ONE*factor,0,offset-origin*factor)
	_ui.draw_set_transform_matrix(_base * pose)
	var uv := PackedVector2Array()
	for point in shape:
		uv.append(point/texture.get_size())
	var colors := WHITE if alpha == 1.0 else PackedColorArray([Color(1,1,1,alpha)])
	_ui.draw_polygon(shape,colors,uv,texture)

func _head() -> void:
	var offset := _body + Vector2(0.8*amount,0)
	if back:
		_piece(Rect2(0,80,80,76),offset,Vector2(40,141))
		_portrait(STUDENT,HAT,Vector2(456,1472),0.105,offset)
	elif id == "student":
		_portrait(STUDENT,STUDENT_FACE,Vector2(510,1472),0.105,offset)
	elif id == "mentor":
		_portrait(MENTOR,MENTOR_FACE,Vector2(80,290),0.49,offset)
	else:
		_portrait(COLLEAGUE,COLLEAGUE_FACE,Vector2(466,1546),0.093,offset)

func _crate() -> void:
	var alpha := 1.0 - smoothstep(0.78,1.0,_hand_off)
	if first_kitchen:
		_ui.draw_set_transform_matrix(_base.translated_local(_basket))
		var cell: Rect2 = Load.CELLS.dill
		_ui.draw_texture_rect_region(Load.PROPS,Rect2(-23,-35,46,49),cell,Color(1,1,1,alpha))
	else:
		_portrait(COLLEAGUE,DILL,Vector2(767,856),0.097,_basket,alpha)
	_piece(Rect2(256,80,56,36),_basket,Vector2(28,11),0,Vector2.ONE,Color(1,1,1,alpha))

# Half of each cycle is planted. Move back at precisely floor speed, then
# recover in the air. The two sides are a half-period apart.
func sole(side: int) -> Vector2:
	var t := fposmod(phase + (0.5 if side == 1 else 0.0),1.0)*2.0
	var travel := 0.5 - t if t < 1.0 else smoothstep(1.0,2.0,t) - 0.5
	var lift := 0.0 if t < 1.0 else sin(PI*(t-1.0))*8.0
	var spread := 10.0 - 4.0*amount*absf(_heading.x)
	var displacement := _heading*travel*_cycle()*0.5 - Vector2(0,lift)
	return Vector2(side*spread,-side*1.6) + displacement*amount

func _leg(side: int) -> void:
	var foot := sole(side)
	var hip := _body+Vector2(side*9,-35 if id == "mentor" else -37)
	var recover := fposmod(phase + (0.5 if side == 1 else 0.0),1.0)*2.0
	var toe := amount*sin(PI*(recover-1.0))*0.4 if recover>1.0 else 0.0
	var frontal := back or absf(_heading.y)>0.7 or (amount<0.1 and side==-1)
	if frontal:
		toe *= 0.15
	var ankle := foot - Vector2(2,9).rotated(toe)
	var shin := ankle-hip
	var bend := minf(8.0,sqrt(maxf(0.0,225.0-shin.length_squared()/4.0)))
	if frontal:
		bend *= side*0.18
	var knee := hip.lerp(ankle,0.5) + Vector2(bend*amount,0)
	var tint := Color("ded5d2") if side==1 else Color.WHITE
	var width := 1.12 if id=="mentor" else 1.0
	if frontal:
		_piece(Rect2(112 if back else 80,120,32,24),foot,Vector2(16,21),toe,Vector2(width,0.8),tint)
	else:
		_piece(Rect2(224,80,32,24),foot,Vector2(14,21),toe,Vector2(width,0.88),tint)
	_piece(Rect2(160,80,32,32),hip,Vector2(16,9),(knee-hip).angle()-PI/2,
		Vector2(width,maxf(0.8,hip.distance_to(knee)/13.0)),tint)
	_piece(Rect2(192,80,32,32),knee,Vector2(16,11),(ankle-knee).angle()-PI/2,
		Vector2(width,(ankle.distance_to(knee)+2.0)/15.0),tint)

func _load_center() -> Vector2:
	if parcel=="soup":
		if id=="mentor":
			return _body+Vector2(0,-25)
		return _body+(Vector2(4,-51) if _away else Vector2(2,-43))
	return _body + (Vector2(4,-51) if _away else Vector2(2,-35))

func _soup_scale() -> float:
	# The close-up scales both the tray and the cook. In the kitchen
	# the parcel keeps the same width when the walker turns.
	return (0.40*_base.y.length() if id=="mentor" else 0.39)

func _grip(side: int) -> Vector2:
	var scale := _base.y.length()
	if parcel=="morning":
		return _load_center()+Vector2(side*21,3)/scale
	if parcel=="soup":
		return _load_center()+Vector2(side*Load.HANDLE_RADIUS*_soup_scale()/scale,0)
	return _load_center()+Vector2(side*(21 if parcel=="basket" else 39)/scale,1)

func _arm(side: int) -> void:
	var broad := id == "mentor"
	var shoulder := _body+Vector2(side*(22 if broad else 15),-68)
	var swing := cos(phase*TAU)*amount*side
	var palm := shoulder + Vector2(side*7+14*swing,32-absf(swing)*5)
	if swing>0:
		palm += Vector2(-side*6,-7)*swing
	if absf(_heading.y)>0.7:
		palm = shoulder + Vector2(side*7+4*swing,30+8*swing)
	var reach := 0.0
	if id == "colleague" and _hand_off < 1.0:
		# Release before the box moves beyond arm's reach.
		reach = 1.0-smoothstep(0.08,0.54,_hand_off)
		palm = palm.lerp(_basket+Vector2(16*side-3,13),reach)
	elif parcel!="":
		reach = 1.0
		palm = _grip(side)
	elif side==-1 and spoon_hand.is_finite():
		reach = 1.0
		palm = spoon_hand
	elif pointing and side==1:
		reach = 1.0
		palm = _body+Vector2(45,-25)
	elif lift_dill>=0.0:
		reach = 1.0
		palm = _body+Vector2(35+side*7,-32-32*lift_dill)
	elif washing:
		reach = 1.0
		palm = _body+Vector2(34+side*7+sin(work_phase+side)*5,-46+cos(work_phase)*5)
	elif back:
		reach = 1.0
		palm = _body+Vector2(side*14,-61)
	var elbow := shoulder.lerp(palm,0.51) + Vector2(side*2-3,1+reach*6)
	if side==-1 and spoon_hand.is_finite():
		elbow += Vector2(-7,8)
	if back and not _away:
		elbow = shoulder + Vector2(side*10,17)
	var upper := elbow - shoulder
	var lower := palm - elbow
	var angle := lower.angle()-PI/2
	var tint := Color("f5e6db") if side==1 else Color.WHITE
	_piece(Rect2(112,80,24,24),elbow,Vector2(11.5,6),angle,
		Vector2(1.0,lower.length()/12.0),tint)
	_piece(Rect2(80,80,32,32),shoulder,Vector2(16,11),upper.angle()-PI/2,
		Vector2(1.08 if broad else 0.84,upper.length()/19.0),tint)
	if side!=-1 or not spoon_hand.is_finite():
		_piece(Rect2(136,80,24,22),palm,Vector2(12,11),angle,Vector2(-side*0.92,1),tint)

# Draw the fingers over the handle at the same local anchor used by _arm.
func grip_spoon(ui: Control) -> void:
	_ui = ui
	_piece(Rect2(136,80,24,22),spoon_hand,Vector2(12,11),-.5)
	ui.draw_set_transform(Vector2.ZERO)
	_ui = null

func approach(distance: float) -> void:
	_heading = Vector2.DOWN
	phase = fposmod(distance/_cycle(),1.0)
	amount = minf(1,(_cycle()-distance)/5)
