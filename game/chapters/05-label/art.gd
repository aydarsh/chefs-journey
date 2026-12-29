extends RefCounted

const Load := preload("res://ui/props.gd")
const Counter := preload("res://ui/worktop.gd")
const MENTOR := preload("res://characters/sprites/talk_mentor.png")
const STUDENT := preload("res://characters/sprites/talk_student.png")
const FRIDGE := preload("res://assets/kitchen/fridge.png")
const PARCELS := preload("res://assets/props/parcels.png")
# Native source rectangles shared with design/chapter-05/05.figcraft.
const END := Rect2(94,49,470,340)
const LONG := Rect2(632,48,820,342)
const ANGLED := Rect2(296,408,919,576)
const MEAT := Rect2(0,930,234,201)
const PAPER := Rect2(220,930,241,201)
const STRIPS := [Rect2(234,930,227,140),Rect2(220,1070,241,61)]
const TAG := Rect2(469,972,203,116)
const NAME := "Говяжья\nлопатка"
const SLOPE := -12.0*PI/180
const OFFSET := Vector2(.11,.065)

func _frame(center: Vector2, width: float, source: Rect2) -> Rect2:
	var size := source.size*(width/source.size.x)
	return Rect2(center-size*.5,size)

func _package(ui, center: Vector2, width: float) -> void:
	ui.draw_texture_rect_region(PARCELS,_frame(center,width,ANGLED),ANGLED)

# Keep the projecting corner of the paper without sampling the next cell.
func _wrap(ui, center: Vector2, width: float, fold := 0.0) -> void:
	var scale := width/PAPER.size.x
	var flat := _frame(center,width,PAPER)
	var open := Color(1,1,1,1-smoothstep(.72,1.0,fold))
	for strip: Rect2 in STRIPS:
		var dest := Rect2(flat.position+(strip.position-PAPER.position)*scale,strip.size*scale)
		ui.draw_texture_rect_region(Load.PROPS,dest,strip,open)
	ui.draw_texture_rect_region(Load.PROPS,_frame(center+Vector2(0,3),width*.66,MEAT),MEAT,open)
	if fold>0:
		# The two edges meet in the middle as the flat paper closes.
		var packed := _frame(center+Vector2(0,9),width*.978,ANGLED)
		for side in 2:
			var amount := smoothstep(side*.18,.82+side*.18,fold)*.5
			if amount>0:
				var origin := Vector2(0 if side==0 else 1-amount,0)
				var extent := Vector2(amount,1)
				var source := Rect2(ANGLED.position+ANGLED.size*origin,ANGLED.size*extent)
				var dest := Rect2(packed.position+packed.size*origin,packed.size*extent)
				ui.draw_texture_rect_region(PARCELS,dest,source)

func table(room, s: Dictionary) -> void:
	var area := Rect2(115.5,373.5,159,111)
	Counter.surface(room,area)
	if s.stage not in ["intro","wrap","sealed"]:
		return
	var center := area.get_center()-Vector2(0,12)
	if s.stage=="sealed":
		_package(room,center,96)
	else:
		_wrap(room,center,88)
	for side in [-1,1]:
		room.draw_texture_rect_region(Load.PROPS,_frame(center+Vector2(30*side,46),40,TAG),TAG)

# KitchenActor has already applied the hand pose. Leave it intact.
func parcel(ui, rect: Rect2, spare := true) -> void:
	var frame := Load.fit(rect,ANGLED.size)
	var w := frame.size.x
	_package(ui,frame.get_center(),w)
	if spare:
		ui.draw_texture_rect_region(Load.PROPS,_frame(frame.get_center()+w*OFFSET,w*.4,TAG),TAG)
		ui.draw_texture_rect_region(Load.PROPS,_frame(frame.position+frame.size*Vector2(.92,.24),w*.4,TAG),TAG)

# Lay out the two lines on the sticker, including its angle on the long side.
func _tag(h, center: Vector2, width: float, angle := 0.0, height := .55, font_ratio := .118) -> void:
	if width<.5:
		return
	var px := maxf(160,width*h.scale.x)
	var size := Vector2(px,px*height)
	h.draw_set_transform(center,angle,Vector2.ONE*width/px)
	h.draw_texture_rect_region(Load.PROPS,Rect2(-size*.5,size),TAG)
	var font_size := roundi(px*font_ratio)
	var bounds: Vector2 = h.font.get_multiline_string_size(NAME,HORIZONTAL_ALIGNMENT_CENTER,-1,font_size)
	var base := Vector2(-px*.49,h.font.get_ascent(font_size)-bounds.y*.5)
	h.draw_multiline_string(h.font,base,NAME,HORIZONTAL_ALIGNMENT_CENTER,px*.96,font_size,-1,h.INK)
	h.draw_set_transform(Vector2.ZERO)

func _signed(h, center: Vector2, width: float) -> void:
	_package(h,center,width)
	_tag(h,center+width*OFFSET,width*.417,SLOPE,.55,.143)

func work(h, area: Rect2, play) -> void:
	if h.measuring:
		return
	Counter.surface(h,area)
	var t: float = play.progress
	var w := area.size.x
	var center := area.position+area.size*Vector2(.5,.37)
	var width := minf(w*.836,area.size.y*.76)
	var first := area.position+area.size*Vector2(.272,.802)
	var spare := area.position+area.size*Vector2(.728,.802)
	var sticker := minf(w*.403,area.size.y*.34)
	var take := smoothstep(.62,1,t) if play.motion=="label" else 0.0
	if h.state.stage =="wrap" or play.motion=="seal":
		_wrap(h,center,width,smoothstep(.08,.94,t) if play.motion=="seal" else 0.0)
	else:
		center.y += 9+take*area.size.y*.3
		width *= .978*(1-.46*take)
		_package(h,center,width)
	var attach := smoothstep(.02,.58,t) if play.motion=="label" else 0.0
	_tag(h,first.lerp(center+width*OFFSET,attach),lerpf(sticker,width*.417,attach),
		SLOPE*attach,.55,lerpf(.118,.143,attach))
	_tag(h,spare.lerp(center+width*Vector2(.42,-.19),take),lerpf(sticker,width*.4,take))

func _end(h, center: Vector2, width: float, signed: bool) -> void:
	h.draw_texture_rect_region(PARCELS,_frame(center,width,END),END)
	if signed:
		_tag(h,center+Vector2(0,width*.035),width*.807,0,.561,.172)

func _long(h, center: Vector2, width: float) -> void:
	h.draw_texture_rect_region(PARCELS,_frame(center,width,LONG),LONG)
	_tag(h,center+Vector2(0,width*.016),width*.68,0,.44,.145)

# Project the complete end and broad face onto the shelf during the pivot.
# The same sticker rotates into view without changing either neighbour.
func _pivot(h, center: Vector2, k: float, t: float) -> void:
	var a := t*PI*.5
	# Fit the diagonal inside the free space. Overlap the transparent
	# margins of the two cells so the paper meets at the fold.
	var depth := k*(1-.09*sin(a*2))
	var end_width := 63.3*depth*cos(a)
	var long_width := 110.4*depth*sin(a)
	var offset := center+Vector2(0,k*10*sin(a*2))
	if end_width>.5:
		var face := offset-Vector2(long_width*.449,0)
		var size := Vector2(end_width,46*k)
		h.draw_texture_rect_region(PARCELS,Rect2(face-size*.5,size),END)
	if long_width>.5:
		var face := offset+Vector2(end_width*.415,0)
		var size := Vector2(long_width,46*k)
		h.draw_texture_rect_region(PARCELS,Rect2(face-size*.5,size),LONG)
		_tag(h,face+Vector2(0,k*1.8),long_width*.68,0,.44,.145)

func _rack(h, frame: Rect2, play, hand: Vector2, width: float, spare: Vector2, tag_width: float) -> void:
	var s: Dictionary = h.state
	var k := frame.size.x/390
	var origin := frame.position+Vector2(0,186*k)
	var narrow := origin+Vector2(131*k,0)
	var wide := origin+Vector2(276*k,0)
	var target := narrow if s.slot=="narrow" else wide
	var size := 63.3*k
	var t := smoothstep(.04,.96,play.progress)
	if s.stage=="parcel":
		for key in ["narrow_spot","wide_spot"]:
			var point := narrow if key=="narrow_spot" else wide
			var zone := Vector2(maxf(48,61*k) if key=="narrow_spot" else 106*k,72*k)
			h.art_zones[key] = Rect2(point-zone*.5,zone)
	if h.measuring:
		return
	for x in [70,192]:
		_end(h,origin+Vector2(x*k,0),size,false)
	if s.stage=="parcel":
		_signed(h,hand,width)
	elif play.motion in ["wide","narrow"]:
		if play.previous=="parcel":
			var point := hand.lerp(target,t)
			if s.slot=="narrow":
				point.y += sin(PI*t)*size*.36
			var extent := lerpf(width,size,t)
			if t<.58:
				_signed(h,point,extent)
			else:
				_pivot(h,point,k,1-smoothstep(.58,.88,t))
		else:
			var point := narrow.lerp(wide,t)+Vector2(0,sin(PI*t)*size*.75)
			_end(h,point,size,false)
	elif play.motion=="turn":
		_pivot(h,target,k,t)
	elif s.route=="turn":
		_long(h,target,110.4*k)
	else:
		_end(h,target,size,s.route=="copy" and play.motion!="copy")
		if play.motion=="copy":
			var finish := target+Vector2(0,size*.035)
			_tag(h,spare.lerp(finish,t),lerpf(tag_width,size*.807,t),0,.561,lerpf(.118,.172,t))

func shelf(h, area: Rect2, play) -> void:
	var s: Dictionary = h.state
	var w := area.size.x
	var k := w/390
	var size := FRIDGE.get_size()
	# Short displays lose only the empty top and bottom of the fridge.
	# Reserve the same row for every choice, including the early call.
	var height := minf(w*.75,h.size.y-534)
	height = clampf(height,w*.32,minf(w*.75,area.size.y-85))
	var trim := (w*.75-height)*.78
	var frame := Rect2(area.position-Vector2(0,trim),Vector2(w,w*.75))
	if not h.measuring:
		var src := Rect2(0,trim*size.x/w,size.x,height*size.x/w)
		h.draw_texture_rect_region(FRIDGE,Rect2(area.position,Vector2(w,height)),src)
	var lower := Rect2(area.position+Vector2(0,height+6),Vector2(w,area.size.y-height-12))
	var mentor: bool = s.stage in ["blocked","done","found"]
	var placing: bool = s.stage=="parcel" or (play.motion in ["wide","narrow"] and play.previous=="parcel")
	var hand := Vector2(110*k,lower.get_center().y-10)
	var width := minf(k*207.4,lower.size.y*1.52)
	var x := 294 if placing else (271 if mentor else 116)
	var spare := Vector2(x*k,lower.get_center().y-18)
	var tag_width := minf((136 if placing else 143)*k,(lower.size.y-32)*1.76)
	_rack(h,frame,play,hand,width,spare,tag_width)
	if not placing and not h.measuring:
		var person := MENTOR if mentor else STUDENT
		var point := Vector2(92 if mentor else 299,0)*k
		var box := Rect2(Vector2(point.x-80*k,lower.position.y),Vector2(160*k,lower.size.y))
		h.draw_texture_rect(person,Load.fit(box,person.get_size()),false)
	if s.route=="" or play.motion=="turn":
		if not h.measuring:
			_tag(h,spare,tag_width)
		if not placing and not play.busy():
			h.art_zones.copy_spot = _frame(spare,tag_width,TAG).grow(4)
		h.words("Запасная",Rect2(spare.x-72,spare.y+tag_width*.28,144,36),h.TEAL)
	elif not play.busy():
		var turn: bool = s.route=="turn"
		var pos := Vector2((266 if mentor else 116)*k,lower.get_center().y-22)
		var extent := minf((199.2 if turn else 175.4)*k,(lower.size.y-40)*(2.2 if turn else 1.36))
		if not h.measuring:
			if turn:
				_long(h,pos,extent)
			else:
				_end(h,pos,extent,true)
		var caption := "Длинная сторона" if turn else "Торец"
		var label_w := minf(w*.59,224)
		h.words(caption,Rect2(pos.x-label_w*.5,pos.y+extent*(.21 if turn else .36),label_w,40),h.TEAL)

func intro(h, area: Rect2) -> void:
	if h.measuring:
		return
	var k := minf(area.size.x/390,area.size.y/299)
	var origin := area.get_center()-Vector2(195,149.5)*k
	h.draw_texture_rect(MENTOR,Rect2(origin+Vector2(3,0)*k,Vector2(221.35,299)*k),false)
	h.draw_texture_rect(STUDENT,Rect2(origin+Vector2(220,0)*k,Vector2(166.88,299)*k),false)

func page(h, area: Rect2) -> void:
	if h.measuring:
		return
	var center := area.get_center()
	var width := minf(area.size.x*.84,area.size.y*1.59)
	if h.state.stage =="wrap":
		_wrap(h,center,width*.75)
	elif h.state.stage=="sealed":
		_package(h,center,width)
	elif h.state.route=="turn":
		_long(h,center,width)
	elif h.state.route=="copy":
		_end(h,center,width*.82,true)
	elif h.state.stage in ["shelf","blocked"]:
		_end(h,center,width*.82,false)
	else:
		_signed(h,center,width)
