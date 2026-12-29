extends RefCounted

const Load := preload("res://ui/props.gd")
const Counter := preload("res://ui/worktop.gd")
const Actor := preload("res://characters/kitchen_actor.gd")
const DESSERT := preload("res://assets/dishes/dessert.png")
const PLATE := preload("res://assets/dishes/pear-plate.png")
enum Food { PIECE, DROP, PUREE, SLICE, FAN, DRESSED }
const ROW := [Vector2(-30,-25),Vector2(30,-25),Vector2(-30,25),Vector2(30,25)]

const FANS := [Vector2(-.165,.105),Vector2(.165,-.105)]
const FAN_SIZE := .36

static func ingredients(h, frame: Rect2, s: Dictionary) -> void:
	var area := Load.fit(frame,Vector2(750,226))
	h.draw_set_transform(area.position,0,Vector2.ONE*area.size.x/750)
	if s.stage=="intro":
		# Read left to right as a recipe. Only prepared portions appear on the table.
		Load.prop(h,Rect2(0,49,116,126),"apple")
		Load.prop(h,Rect2(78,39,110,142),"pear")
		h.draw_line(Vector2(193,113),Vector2(241,113),h.TEAL,8,true)
		h.draw_polyline(PackedVector2Array([Vector2(221,91),Vector2(243,113),Vector2(221,135)]),h.TEAL,8,true)
		_plate(h,s,Vector2(356,113),208)
		_board(h,s,Vector2(575,113),210)
		Load.prop(h,Rect2(635,95,115,109),"spoon")
	else:
		_plate(h,s,Vector2(106,113),208)
		_board(h,s,Vector2(323,113),210)
		for i in 2:
			bowl(h,s,i,Vector2(508+158*i,92),158)
	h.draw_set_transform(Vector2.ZERO)

static func _rect(center: Vector2, size: Vector2) -> Rect2:
	return Rect2(center-size*.5,size)

# The six cells are intact sprites. During a swipe reveal only the
# already traversed portion of the dressed fan over the plain fan.
static func food(h, index: int, center: Vector2, width: float, left := 0.0, right := 1.0) -> void:
	if left>=right:
		return
	var unit := Rect2(left,0,right-left,1)
	var cell := Vector2(index%3,0 if index<3 else 1)
	var dest := Rect2(center+(unit.position-Vector2.ONE*.5)*width,unit.size*width)
	h.draw_texture_rect_region(DESSERT,dest,Rect2((cell+unit.position)*512,unit.size*512))

static func bowl(h, s: Dictionary, i: int, center: Vector2, width: float, moving := false, swipe := Vector2.ZERO) -> void:
	Load.prop(h,_rect(center+Vector2(0,.154*width),Vector2.ONE*width),"bowl")
	var apples := (int(s.apples)&(1<<i))!=0
	var puree := (int(s.puree)&(1<<i))!=0
	if puree and (not apples or moving):
		food(h,Food.PUREE,center,width*.73)
	if apples and not moving:
		var top: bool = puree and s.route=="over"
		var pos := center+Vector2(0,-width*.04)
		var side := width*.775
		food(h,Food.DRESSED if top else Food.FAN,pos,side)
		if swipe!=Vector2.ZERO and not top:
			food(h,Food.DRESSED,pos,side,swipe.x,swipe.y)

static func servings(h, area: Rect2) -> void:
	var side := minf(area.size.x*.48,area.size.y*1.13)
	for i in 2:
		bowl(h,h.state,i,area.position+area.size*Vector2(.25+.5*i,.34),side)

static func _plate(h, s: Dictionary, center: Vector2, width: float, effect := "", t := 1.0, carrying := false) -> void:
	var size := PLATE.get_size()*width/PLATE.get_width()
	h.draw_texture_rect(PLATE,_rect(center,size),false)
	var k := width/198
	if s.mashed!=15 or (effect.begins_with("mashed") and t<.7):
		for i in 4:
			var hit := (int(s.mashed)&(1<<i))!=0
			var pos: Vector2 = center+ROW[i]*k
			if not hit or (effect=="mashed"+str(i) and t<.35):
				food(h,Food.PIECE,pos,65*k)
			else:
				food(h,Food.PUREE,pos,57*k)
	else:
		var scoops := 2-int(s.puree!=0)-int(s.puree==3)-int(s.loaded or carrying)
		if scoops>0:
			food(h,Food.PUREE,center,k*(142 if scoops==2 else 88))

static func _board(h, s: Dictionary, center: Vector2, width: float) -> void:
	Load.prop(h,_rect(center,Vector2.ONE*width),"board")
	for i in 2:
		if (int(s.apples)&(1<<i))==0:
			food(h,Food.FAN,center+FANS[i]*width,width*FAN_SIZE)

static func spoon(h, tip: Vector2, scale: float, loaded: bool, facing := 1) -> void:
	h.draw_set_transform(tip,0,Vector2(facing,1)*scale)
	Load.prop(h,Rect2(-59,-149,220,205),"spoon")
	if loaded:
		food(h,Food.DROP,Vector2(0,-6),82)
	h.draw_set_transform(Vector2.ZERO)

static func kitchen(room, s: Dictionary) -> void:
	Counter.surface(room,Rect2(115.5,373.5,159,111))
	_plate(room,s,Vector2(162,404),81)
	_board(room,s,Vector2(236,405),62)
	for i in 2:
		bowl(room,s,i,Vector2(161+68*i,449),56)
	spoon(room,Vector2(183,416),.21,s.loaded)

static func _scale(w: float) -> float:
	return clampf(w/360,.91,1.14)

static func _tip(plate: Vector2, k: float, effect: String, t: float) -> Vector2:
	return plate+Vector2(37,54)*k*(smoothstep(0,1,t) if effect=="scoop" else 1.0)

static func on_spoon(h, p: Vector2) -> bool:
	var k := _scale(h.size.x)
	var tip := _tip(h.size*Vector2(.32,.29),k,h.pear_panels.effect,h.pear_panels.progress)
	var grip := tip+Vector2(118,-110)*.51*k
	return Geometry2D.get_closest_point_to_segment(p,tip,grip).distance_to(p)<=maxf(24,24*k)

static func fan(size: Vector2, i: int) -> Rect2:
	var span := minf(.405*size.x,size.y*.216)
	return _rect(size*Vector2(.27+.46*i,.55),Vector2(span*.79,maxf(48,span*.44)))

static func table(h, t: float, effect: String) -> void:
	var s: Dictionary = h.state
	var w: float = h.size.x
	var height: float = h.size.y
	var k := _scale(w)
	var plate := Vector2(.32*w,.29*height)
	var board := Vector2(.776*w,.29*height)
	var span := minf(.405*w,height*.216)
	var spoon_pos := _tip(plate,k,effect,t)
	var play = h.get_meta("pear_play",null) if h.has_meta("pear_play") else null
	var held: String = "" if play==null else play.held
	var carrying: bool = s.route=="over" and (held=="carry" or held.begins_with("pour_"))
	if s.stage=="mash":
		for i in 4:
			if (int(s.mashed)&(1<<i))==0:
				h.art_zones["mash_"+str(i)] = _rect(plate+ROW[i]*k,Vector2(50,48))
	if s.stage=="puree" and not s.loaded:
		h.art_zones.scoop = _rect(plate,Vector2(108,69)*k)
	if not h.measuring:
		var surface := Rect2(9,height*.121,w-18,height*.572)
		Counter.surface(h,surface)
		var slide := 1.0-smoothstep(0,.65,t) if effect=="prepare" else 0.0
		_plate(h,s,plate,198*k,effect,t,carrying)
		_board(h,s,board-Vector2(0,24)*slide,139*k)
	for i in 2:
		var center := Vector2((.27+.46*i)*w,.55*height)
		var key := "pour_"+str(i)
		var area := _rect(center+Vector2(0,span*.10),Vector2(.87,.64)*span)
		if s.stage=="apples" and (int(s.apples)&(1<<i))==0:
			h.art_zones["apple_"+str(i)] = area
		if s.stage=="puree" and s.loaded:
			h.art_zones[key] = fan(h.size,i) if s.route=="over" else area
		if h.measuring:
			continue
		var swipe := Vector2.ZERO
		if held==key and s.route=="over":
			var u := clampf((play.pointer.x-center.x)/(span*.775)+.5,0,1)
			swipe = Vector2(0,u) if play.origin.x<center.x else Vector2(u,1)
		var moving := effect=="apples"+str(i) and t<.90
		bowl(h,s,i,center,span,moving,swipe)
		if moving:
			var start: Vector2 = board+FANS[i]*139*k
			var target := center-Vector2(0,span*.04)
			var progress := smoothstep(0,.90,t)
			var width := lerpf(139*k*FAN_SIZE,span*.775,progress)
			food(h,Food.FAN,start.lerp(target,progress),width)
		if effect=="puree"+str(i) and s.route=="under":
			spoon_pos = spoon_pos.lerp(center,sin(PI*t))
	if h.measuring:
		return
	if effect.begins_with("mashed"):
		var point: Vector2 = plate+ROW[int(effect.right(1))]*k
		spoon_pos = spoon_pos.lerp(point,smoothstep(0,.28,t)-smoothstep(.60,1,t))
	if held=="carry" or held.begins_with("pour_") or held.begins_with("mash_") or held=="scoop":
		spoon_pos = play.pointer
	var loaded: bool = carrying or s.loaded or (effect.begins_with("puree") and s.route=="under" and t<.50)
	spoon(h,spoon_pos,.51*k,loaded,-1 if spoon_pos.x>w*.60 else 1)

static func tasting(h, area: Rect2, effect: String, t: float) -> void:
	var w := area.size.x
	var tabletop := Rect2(area.position+area.size*Vector2(0,.58),area.size*Vector2(1,.42))
	var scale := minf(w/189,tabletop.size.y/105)
	var k := minf(scale,(tabletop.position.y-area.position.y)/152)
	var walk := t if effect=="walk" else 1.0
	var under: bool = h.state.route=="under"
	var tasting_now: bool = h.modal=="pear_done"
	var spoons := []
	for i in [1,0]:
		var actor := Actor.new("mentor" if i==0 else "student")
		var pos := Vector2(area.position.x+(.25+i*.50)*w,tabletop.position.y+7*k)
		var facing := 1 if i==0 else -1
		var size := k
		if i==0 and walk<1:
			size *= lerpf(.74,1,walk)
			pos.y -= 44*k*(1-walk)
			actor.approach(44*walk)
		if tasting_now and (i==0 or under):
			var lift := smoothstep(.44,.9,t) if i==0 and under else smoothstep(0,.64 if not under else .43,t)
			actor.spoon_hand = Vector2(-23,-21).lerp(Vector2(-21,-54),lift)
			spoons.append([actor,pos,lift,facing])
		actor.draw(h,pos,facing,size)
	Counter.surface(h,tabletop)
	servings(h,tabletop.grow(-6))
	for sample in spoons:
		_taste(h,sample[0],sample[1],sample[2],sample[3],k,under)

static func _taste(h, actor, feet: Vector2, lift: float, facing: int, k: float, under: bool) -> void:
	var hand: Vector2 = feet+actor.spoon_hand*Vector2(facing,1)*k
	var line := Vector2.from_angle(lerpf(.97,-.45,lift)+smoothstep(.76,1,lift)*.29)*Vector2(facing,1)*44*k
	var tip := hand+line
	# Grip at (177,39) and scoop at (59,149) on the metal spoon.
	var axis := Vector2(-118,110)
	h.draw_set_transform(hand,line.angle()-axis.angle(),Vector2.ONE*line.length()/axis.length())
	Load.prop(h,Rect2(-177,-39,220,205),"spoon")
	h.draw_set_transform(Vector2.ZERO)
	actor.grip_spoon(h)
	if lift>0:
		if under:
			food(h,Food.DROP,tip,22*k)
		food(h,Food.SLICE,tip-Vector2(0,7)*k,31*k)
		if not under:
			h.draw_set_transform(tip-Vector2(0,7)*k,.34,Vector2(1,.48))
			food(h,Food.PUREE,Vector2.ZERO,18*k)
			h.draw_set_transform(Vector2.ZERO)
