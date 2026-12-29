extends RefCounted

const Dialogue := preload("res://ui/dialogue.gd")

const Load := preload("res://ui/props.gd")
const Counter := preload("res://ui/worktop.gd")
const SIDES := ["left","right"]
const TIP := Vector2(.27,.73)

static func kitchen(room, s: Dictionary) -> void:
	var area := Rect2(115.5,373.5,159,111)
	Counter.surface(room,area)
	var trial: bool = s.stage not in ["intro","original","carry","done"]
	Load.prop(room,Counter.centered(area,Vector2(.31,.20),.19),"garlic")
	Load.prop(room,Counter.centered(area,Vector2(.50,.20),.19),"jug")
	Load.prop(room,Counter.centered(area,Vector2(.69,.20),.22 if trial else .145),
		"bowl" if s.stage in ["intro","original"] else "sauce")
	for i in 2:
		var x := .25+.50*i
		Load.prop(room,Counter.centered(area,Vector2(.15+.70*i,.26),.23),"spoon")
		var marked: bool = s.marks==(1<<i)
		var box := Counter.centered(area,Vector2(x,.68),.28 if trial and i==1 else .38)
		var depth := .64 if i==1 and s.stage=="thick" else 1.0
		_surface(room,Load.fit(box,Load.CELLS.sauce.size),depth if marked else 0.0,1.0,false)

# The bowl, flower and rim stay fixed. Only blend the sauce behind the spoon.
static func _surface(h, frame: Rect2, depth: float, reveal: float, reverse: bool) -> void:
	Load.prop(h,frame,"sauce")
	if depth<=0 or reveal<=0:
		return
	var patch := Rect2(47,36,128,82)
	if reverse:
		patch.position.x += patch.size.x*(1-reveal)
	patch.size.x *= reveal
	var k := frame.size.x/Load.CELLS.sauce.size.x
	var dest := Rect2(frame.position+patch.position*k,patch.size*k)
	# Keep a narrow groove legible on the small tasting bowl.
	for mark in ["shallow","deep"]:
		var alpha := minf(1,depth*6) if mark=="shallow" else smoothstep(0,.24,depth)*(.32+.68*smoothstep(.55,1,depth))
		if alpha>0:
			var src := Rect2(Load.CELLS[mark].position+patch.position,patch.size)
			h.draw_texture_rect_region(Load.PROPS,dest,src,Color(1,1,1,alpha))

static func _spoon(play, side: String, frame: Rect2, rest: Rect2, done: bool) -> Rect2:
	var spoon := rest
	if done:
		var t: float = play.elapsed
		var point := Vector2(.29,.56).lerp(Vector2(.71,.26),smoothstep(play.DIP,play.DIP+play.STROKE,t))
		var at := frame.position+frame.size*point-rest.size*TIP
		var reach := smoothstep(0,play.DIP,t)-smoothstep(play.DIP+play.STROKE,play.SWEEP,t)
		spoon.position = rest.position.lerp(at,reach)
	elif play.held==side and (play.entered or play.pointer!=play.origin):
		spoon.position = play.pointer-rest.size*TIP
	return spoon

# Endpoints on the same 222 × 186 cell as the two sauce textures.
static func guide(s: Dictionary, play, side: String, frame: Rect2) -> PackedVector2Array:
	if play.busy() or s.stage not in ["original","thick","thin","match_sample"] or (play.held==side and play.entered):
		return []
	if int(s.marks) & (1 if side=="left" else 2):
		return []
	var k := frame.size.x/Load.CELLS.sauce.size.x
	return [frame.position+Vector2(64,104)*k,frame.position+Vector2(158,48)*k]

static func _arrow(h, line: PackedVector2Array, k: float, selected: bool) -> void:
	var head := PackedVector2Array([line[1]-Vector2(27,4)*k,line[1],line[1]+Vector2(-9,26)*k])
	var ink: Color = Color("a53610") if selected else h.TEAL
	for i in 2:
		var color: Color = h.PAPER if i==0 else ink
		var radius := (8 if i==0 else 4)*k
		h.draw_line(line[0],line[1],color,2*radius,true)
		h.draw_polyline(head,color,2*radius,true)
		for point in head:
			h.draw_circle(point,radius,color,true,-1,true)
		h.draw_circle(line[0],(13 if i==0 else 8)*k,color,true,-1,true)

static func _highlight(h, spoon: Rect2) -> void:
	# Use the spoon's own alpha mask to outline the whole handle and bowl.
	for i in 12:
		var offset := Vector2.RIGHT.rotated(TAU*i/12)
		h.draw_texture_rect_region(Load.PROPS,Rect2(spoon.position+offset*4,spoon.size),Load.CELLS.spoon,h.TEAL)
	for i in 8:
		var offset := Vector2.RIGHT.rotated(TAU*i/8)
		h.draw_texture_rect_region(Load.PROPS,Rect2(spoon.position+offset*2,spoon.size),Load.CELLS.spoon,Color(3,3,3))

static func _frame(center: Vector2, width: float, item := "sauce") -> Rect2:
	var size: Vector2 = Load.CELLS[item].size*width/Load.CELLS[item].size.x
	return Rect2(center-size*.5,size)

static func _liquid(h, center: Vector2, radius: Vector2, sauce: bool, angle: float, opacity := 1.0) -> void:
	if radius.y<.4:
		return
	# Sample the contents of the actual bowl or jug, without their ceramic rims.
	var source := Vector2(1260,790) if sauce else Vector2(557,766)
	var sample := Vector2(61,30) if sauce else Vector2(34,11)
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 32:
		var unit := Vector2.RIGHT.rotated(TAU*i/32)
		points.append(center+(unit*radius).rotated(angle))
		uv.append((source+unit*sample)/Load.PROPS.get_size())
	h.draw_polygon(points,PackedColorArray([Color(1,1,1,opacity)]),uv,Load.PROPS)

static func _aim(frame: Rect2) -> Vector2:
	return frame.position+frame.size*Vector2(.5,.41)

# The spout is at (7,62) in the 223 x 205 jug cell. Move the tilted
# jug by that anchor so the stream meets the sauce at every scale.
static func _pour(h, play, jug: Rect2, bowl: Rect2, rest: Rect2) -> Rect2:
	var time: float = play.elapsed-(play.SWAP if play.motion=="apply" else 0.0)
	var span: float = play.POUR[play.motion]
	var lift := smoothstep(0,.48,time)-smoothstep(span-.44,span,time)
	var angle := -1.05*(smoothstep(.20,.55,time)-smoothstep(span-.47,span-.14,time))
	var offset := (Vector2(7,62)-Load.CELLS.jug.size*.5)*jug.size.x/223.0
	var target := _aim(bowl)
	var center := jug.get_center().lerp(target-Vector2(3,bowl.size.y*.42+54)-offset.rotated(-1.05),lift)
	var spout := center+offset.rotated(angle)
	var amount := 1.0 if play.motion=="apply" else (.76 if play.motion=="large" else .45)
	var flow := smoothstep(.54,.65,time)-smoothstep(span-.59,span-.46,time)
	if flow>0:
		var width := (5.0+9.0*amount)*flow
		var bottom := spout.lerp(target,smoothstep(.54,.69,time))
		var stream := PackedVector2Array([spout,spout.lerp(bottom,.24)+Vector2(-2,0),bottom])
		h.draw_polyline(stream,Color("c5976b"),width+2.0,true)
		h.draw_polyline(stream,Color("fffdf0"),width,true)
	h.draw_set_transform(center,angle)
	Load.prop(h,Rect2(-jug.size*.5,jug.size),"jug")
	h.draw_set_transform(Vector2.ZERO)
	var mix := clampf((time-span)/play.STIR,0,1)
	var spread := smoothstep(.67,span-.46,time)*(1-mix)
	if spread>0:
		var radius := bowl.size*Vector2(.31,.16)*amount*spread
		_liquid(h,target+Vector2.RIGHT.rotated(mix*TAU*2)*radius.x*mix,radius,false,0,1-mix)
	var spoon := rest
	spoon.position.x -= lift*rest.size.x*1.04
	return spoon

static func _scoop(h, play, rest: Rect2, src: Rect2, dst: Rect2) -> Rect2:
	var t: float = play.elapsed
	var tip := rest.position+rest.size*TIP
	var carry := smoothstep(.55,1.52,t)
	var reach := smoothstep(0,.42,t)
	if play.motion=="sample":
		reach -= smoothstep(1.63,play.SCOOP,t)
	var at := _aim(src).lerp(_aim(dst),carry)
	at -= Vector2(42,19)*sin(PI*carry)
	var spoon := Rect2(tip.lerp(at,reach)-rest.size*TIP,rest.size)
	if play.motion=="sample" and t>1.46 and t<1.78:
		_liquid(h,_aim(dst),dst.size*Vector2(.38,.21)*smoothstep(1.46,1.78,t),true,0)
	Load.prop(h,spoon,"spoon")
	var level := smoothstep(.33,.56,t)-smoothstep(1.50,1.72,t)
	if level>0:
		_liquid(h,spoon.position+spoon.size*TIP,spoon.size*Vector2(.204,.134)*level,true,-.55)
	return spoon

static func _mix(play, rest: Rect2, bowl: Rect2) -> Rect2:
	var t: float = (play.elapsed-play.stir_start())/play.STIR
	var reach := 1-smoothstep(.79,1,t)
	if play.motion!="thicken":
		reach *= smoothstep(0,.20,t)
	var circle := Vector2.RIGHT.rotated(t*TAU*2.35)*Vector2(.18,.115)*bowl.size
	var at := _aim(bowl)+circle*smoothstep(0,.12,t)
	return Rect2(rest.position.lerp(at-rest.size*TIP,reach),rest.size)

static func _label(h, line: String, x: float, y: float, width: float) -> void:
	h.words(line,Rect2(x-width*.5,y,width,30))

static func table(h, play, bottom: float, caption: String, extra: float) -> void:
	var s: Dictionary = h.state
	var together: bool = s.stage in ["carry","done"] and not play.busy()
	var top: float = h.size.y*.266 if together else maxf(76,h.size.y*.11)
	var area := Rect2(9,top,h.size.x-18,bottom+extra-top)
	if not h.measuring:
		if together:
			Dialogue.pair(h,Rect2(14,72,h.size.x-28,top-77))
		Counter.surface(h,area)
	var w := area.size.x
	var cap: float = h.pear_panels._height(h,caption,w-18)+3 if caption!="" else 0
	if cap>0:
		h.words(caption,Rect2(18,bottom+extra-cap-9,w-18,cap),Color("123942"))
	# Keep the entire worktop still when a result caption appears or disappears.
	var label_y := bottom-74
	var room := label_y-top-44
	var spoon_w := clampf(room*.219,52,76)
	var width := minf(w*.407,(room-spoon_w-7)/1.48)
	if together:
		width = minf(w*.32,(room-spoon_w-7)/1.22)
	var left_x := area.position.x+w*.25
	var right_x := area.position.x+w*.75
	var far_x := area.position.x+w*.77
	var front := Vector2(right_x,label_y-width*.43-4)
	var rear_height := width*(.18 if together else .316)
	var rear := Vector2(far_x,top+rear_height+8)
	var jug := _frame(Vector2(area.position.x+w*.44,rear.y),width*(.39 if together else .56),"jug")
	var spoon_y := (rear.y+rear_height+30+front.y-width*.42)*.5
	if not h.measuring:
		Load.prop(h,_frame(Vector2(area.position.x+w*.155,rear.y),width*(.38 if together else .47),"garlic"),"garlic")
		if play.motion not in play.POUR:
			Load.prop(h,jug,"jug")
	_label(h,"Кефир",jug.get_center().x,rear.y+rear_height,w*.25)

	# Slide the two bowls past one another in separate lanes. The sample
	# stays at 55% of the portion's diameter at the same distance.
	var trial := 0.0 if s.stage=="original" or together else 1.0
	if play.motion=="sample":
		trial = smoothstep(play.SCOOP,play.SCOOP+play.SWAP,play.elapsed)
	elif play.motion=="apply":
		trial = 1-smoothstep(0,play.SWAP,play.elapsed)
	var arc := sin(PI*trial)
	var big := _frame(front.lerp(rear,trial)+Vector2.RIGHT*w*.065*arc,width*lerpf(1,.75,trial))
	var small := _frame(rear.lerp(front,trial)-Vector2.RIGHT*w*.224*arc,width*.55*lerpf(.75,1,trial))
	var testing := trial>.5
	var back := big if testing else small
	var right := small if testing else big
	var empty: bool = s.stage=="original" or (play.motion=="sample" and play.elapsed<1.78)
	if not h.measuring:
		Load.prop(h,back,"bowl" if empty else "sauce")
	if arc<.1:
		_label(h,"Моя порция" if testing else ("Для пробы" if empty else "Моя проба"),far_x,rear.y+rear_height,w*.445)
	for side in SIDES:
		var own: bool = side=="right"
		var frame := right if own else _frame(Vector2(left_x,front.y),width)
		var x := right_x if own else left_x
		var rest := _frame(Vector2(x,spoon_y),spoon_w,"spoon")
		var spoon := _spoon(play,side,frame,rest,s.stage=="done")
		if not play.busy():
			var hit := (frame.size*Vector2(.84,.48)).max(Vector2(54,48))
			h.art_zones[side] = Rect2(_aim(frame)-hit*.5,hit)
			h.art_zones["bowl_"+side] = frame
			h.art_zones["spoon_"+side] = spoon
		if not h.measuring:
			var reveal: float = 1.0
			if s.stage=="done":
				reveal = smoothstep(play.DIP,play.DIP+play.STROKE,play.elapsed)
			elif play.held==side:
				reveal = play.progress()
			_surface(h,frame,play.depth(s,side),reveal,play.held==side and play.pointer.x<play.origin.x)
			var line := guide(s,play,side,frame)
			if not line.is_empty():
				_arrow(h,line,frame.size.x/Load.CELLS.sauce.size.x,play.selected==side)
			if play.selected==side:
				_highlight(h,spoon)
			if own and play.motion in play.POUR:
				spoon = _pour(h,play,jug,frame,rest)
			if own and play.stirring():
				spoon = _mix(play,rest,frame)
			if own and play.motion in ["sample","thicken"] and play.elapsed<play.SCOOP:
				_scoop(h,play,rest,big,small)
			else:
				Load.prop(h,spoon,"spoon")
		if not own or arc<.1:
			_label(h,("Моя проба" if testing else "Моя порция") if own else "Образец",x,label_y,w*.49)
