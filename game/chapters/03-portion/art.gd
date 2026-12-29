extends RefCounted

const Load := preload("res://ui/props.gd")
const Counter := preload("res://ui/worktop.gd")
const Actor := preload("res://characters/kitchen_actor.gd")
const LEVELS := ["bowl","half","full"]

static func _pile(area: Rect2, i: int, n: int, span: float) -> Rect2:
	# Leave the near-left side free for the next cut and its knife.
	var at := Vector2(.52,.30)
	if n==2:
		at = [Vector2(.66,.25),Vector2(.38,.35)][i]
	elif n==3:
		at = [Vector2(.65,.21),Vector2(.63,.35),Vector2(.36,.35)][i]
	return Counter.centered(area,at,span*96.0/155.0)

static func _bowl(h, frame: Rect2, level: int) -> void:
	Load.prop(h,frame,LEVELS[level])
	if level==1:
		var width := frame.size.x
		var center := frame.get_center()-Vector2(0,width*21/155)
		var size := Vector2.ONE*width*88/155
		Load.prop(h,Rect2(center-size*.5,size),"pile")

static func kitchen(room, s: Dictionary) -> void:
	var area := Rect2(115.5,373.5,159,111)
	Counter.surface(room,area)
	Load.prop(room,Counter.centered(area,Vector2(.52,.28),.47),"board")
	Load.prop(room,Counter.centered(area,Vector2(.16,.18),.20),"knife")
	Load.prop(room,Counter.centered(area,Vector2(.16,.40),.15-.02*(2 if s.route=="extra" else maxi(0,s.board+s.bowl-1))),"carrot")
	# The first pile is already on the board when the student arrives.
	var piles: int = 1 if s.stage=="intro" else s.board
	for i in piles:
		Load.prop(room,_pile(area,i,piles,.36),"pile")
	if s.route=="extra" and s.board==0:
		Load.prop(room,Counter.centered(area,Vector2(.42,.30),.22),"pile")
	for i in 2:
		_bowl(room,Counter.centered(area,Vector2(.26+.48*i,.735),.36),2 if i==0 else s.bowl)

# Point out the right serving without moving either bowl.
static func presentation(h, top: float, t: float) -> void:
	var area := Rect2(9,top*.57,h.size.x-18,top*.43-8)
	var width := minf(area.size.x*.34,(area.size.y-32)*.95)
	var dy := (area.size.y-32)*.55
	if not h.measuring:
		Counter.surface(h,area)
		if h.state.route=="extra":
			Load.prop(h,Counter.centered(area,Vector2(.89,.30),.20),"board")
			Load.prop(h,Counter.centered(area,Vector2(.90,.31),.105),"pile")
	for i in 2:
		var center := area.position+Vector2(area.size.x*(.22 if i==0 else .65),dy)
		if not h.measuring:
			_bowl(h,Rect2(center-Vector2.ONE*width*.5,Vector2.ONE*width),2)
		var label := "Образец" if i==0 else ("↑ Моя миска" if t<1 else "Моя миска")
		var label_width := area.size.x*(.34 if i==0 else .52)
		h.words(label,Rect2(center.x-label_width*.5,area.end.y-34,label_width,34))

# Pivot the blade around the fingers. Only a new request starts a cut.
static func _knife(h, area: Rect2, target: Vector2, t: float) -> void:
	var width := minf(area.size.x*.26,h.size.y*.12)
	var grip := area.position+area.size*Vector2(.17,.17)+Vector2(.29,-.29)*width
	var reach := smoothstep(.10,.33,t)-smoothstep(.72,.93,t)
	var lift := sin(PI*clampf((t-.33)/.39,0,1)*2)
	grip = grip.lerp(target+Vector2(.49,-.50)*width,reach)
	grip.y -= absf(lift)*width*.12
	h.draw_set_transform(grip,.25*absf(lift),Vector2.ONE*width)
	Load.prop(h,Rect2(-.79,-.21,1,1),"knife")
	h.draw_set_transform(Vector2.ZERO)
	if t>0 and t<1:
		var hand := smoothstep(0,.1,t)-smoothstep(.93,1,t)
		var wrist := Vector2(grip.x,lerpf(area.position.y-10,grip.y,hand))
		var scale := width/50
		var length := maxf(0,wrist.y-area.position.y)
		h.draw_texture_rect_region(Actor.UNIFORMS,Rect2(wrist.x-12*scale,area.position.y,24*scale,length),Rect2(560,435,120,56))
		h.draw_set_transform(wrist,.12,Vector2.ONE*scale)
		h.draw_texture_rect_region(Actor.UNIFORMS,Rect2(-12,-11,24,22),Rect2(680,400,120,110))
		h.draw_set_transform(Vector2.ZERO)

static func card_top(h) -> float:
	return minf(h.size.y*.69,h.size.y-225) if h.factor>1.15 else h.size.y*.69

static func table(h, t: float) -> void:
	var s: Dictionary = h.state
	var top := maxf(75,h.size.y*.11)
	var area := Rect2(9,top,h.size.x-18,card_top(h)-12-top)
	var play = h.get_meta("when_play") if h.has_meta("when_play") else null
	var held: String = "" if play==null else play.held
	var span := minf(area.size.x*.42,h.size.y*.21)
	if not h.measuring:
		Counter.surface(h,area)
		var board := Counter.centered(area,Vector2(.51,.30),minf(.68,h.size.y*.32/area.size.x))
		Load.prop(h,board,"board")
		if s.route=="extra" and s.board==0:
			Load.prop(h,Counter.centered(area,Vector2(.39,.33),span*96/155/area.size.x),"pile")
	for i in 2:
		var center := area.position+area.size*Vector2(.25+.50*i,.73)
		var frame := Load.fit(Rect2(center-Vector2.ONE*span*.5,Vector2.ONE*span),Load.CELLS.bowl.size)
		if t>=1:
			h.art_zones["sample" if i==0 else "bowl"] = frame
		if not h.measuring:
			_bowl(h,frame,2 if i==0 else s.bowl)
		var label := Vector2(area.size.x*.48,34)
		h.words("Образец" if i==0 else "Моя миска",Rect2(center+Vector2(0,area.size.y*.20)-label*.5,label))
	var target := area.get_center()
	for i in s.board:
		var key := "pile_"+str(i)
		var pile := Load.fit(_pile(area,i,s.board,span/area.size.x),Load.CELLS.pile.size)
		if t>=1:
			h.art_zones[key] = pile
		target = pile.get_center()
		if not h.measuring and key!=held:
			if i==s.board-1 and t<.69:
				pile = pile.grow(-pile.size.y*.49*(1-smoothstep(.35,.68,t)))
			Load.prop(h,pile,"pile")
	if h.measuring:
		return
	# Move the same carrot under the blade, then return the smaller remainder.
	var source := Counter.centered(area,Vector2(.12,.38),.17)
	var reach := smoothstep(.02,.33,t)-smoothstep(.68,.95,t)
	var portions: int = 3 if s.route=="extra" else s.bowl+s.board
	var cuts := maxf(0,portions-1-(1-smoothstep(.35,.68,t)))
	source.position += (target-source.get_center())*reach
	Load.prop(h,source.grow(-source.size.x*.08*cuts),"carrot")
	_knife(h,area,target,t)
	if held!="" and h.art_zones.has(held):
		var moving: Rect2 = h.art_zones[held]
		moving.position += play.pointer-play.origin
		Load.prop(h,moving,"pile")
