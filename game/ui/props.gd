extends RefCounted

# One sheet, four empty fixtures. The same movable items are used at both scales.
const KITCHEN = preload("res://assets/kitchen/kitchen.png")
const RACK := Rect2(3,3,621,621)
const FRIDGE_DRAWER := Rect2(644,167,592,376)
const CLOSED := Rect2(3,630,621,621)
const OPEN := Rect2(630,630,621,621)

# Rest on the shelf even when the narrow kitchen view limits the sprite width.
static func _on_shelf(frame: Rect2, x: float, y: float, bounds: Vector2, item: String) -> Rect2:
	var target := fit(Rect2(Vector2.ZERO,frame.size*bounds),CELLS[item].size)
	target.position = frame.position+frame.size*Vector2(x,y)-target.size*Vector2(.5,1.0)
	return target

static func rack(ui: Control, frame: Rect2, items: Array, moved: bool, held := false) -> void:
	ui.draw_texture_rect_region(KITCHEN,frame,RACK)
	var top := _on_shelf(frame,.5,.434,Vector2(.72,.42),"basket")
	basket(ui,top,[] if "onion" in items else ["onion"])
	var revealed := moved or "carrot" in items
	if revealed and "carrot" not in items:
		prop(ui,_on_shelf(frame,.36,.88,Vector2(.40,.36),"carrot"),"carrot")
	if not held:
		var x := .70 if revealed else .38
		prop(ui,_on_shelf(frame,x,.89,Vector2(.40,.41),"dill"),"dill")

static func potato_drawer(ui: Control, frame: Rect2, opened: bool, close_up: bool) -> void:
	var source := OPEN if opened else CLOSED
	if not close_up:
		source = Rect2(675,849,532,354) if opened else Rect2(104,879,414,116)
	ui.draw_texture_rect_region(KITCHEN,frame,source)
	if opened:
		var center := Vector2(.5,.52) if close_up else Vector2(.5,.28)
		var size := frame.size*Vector2(.46,.29 if close_up else .51)
		prop(ui,Rect2(frame.position+frame.size*center-size*.5,size),"potato")

static func fit(rect: Rect2, aspect: Vector2) -> Rect2:
	var scale := minf(rect.size.x/aspect.x,rect.size.y/aspect.y)
	return Rect2(rect.get_center()-aspect*scale*.5,aspect*scale)

# Complete transparent cells from the approved prop sheet, in source pixels.
const PROPS = preload("res://assets/props/props.png")
const DIVIDER = preload("res://assets/kitchen/divider.png")
const TULIP := preload("res://assets/props/tulip.svg")
# Sally's placements in the native cells. Register the paint to the
# fitted ceramic, including when a tray is rotated or partly in a doorway.
const TULIPS := {
	"bowl":[Vector3(87,132,48)],
}
const CELLS := {
	"spoon":Rect2(235,705,220,205), "garlic":Rect2(4,705,220,205), "jug":Rect2(460,705,223,205),
	"sauce":Rect2(1149,715,222,186), "deep":Rect2(689,715,222,186), "shallow":Rect2(917,715,222,186),
	"pile":Rect2(252,505,209,186), "half":Rect2(689,505,222,186), "full":Rect2(917,505,222,186),
	"basket":Rect2(0,8,239,243), "onion":Rect2(247,12,213,238),
	"potato":Rect2(466,44,225,199), "carrot":Rect2(700,9,219,243),
	"dill":Rect2(920,6,232,248), "note":Rect2(1156,33,213,205),
	"apple":Rect2(925,258,213,229), "pear":Rect2(1165,258,185,229),
	"board":Rect2(232,272,237,210), "knife":Rect2(468,269,217,217),
	"tray":Rect2(3,508,249,184), "bowl":Rect2(462,505,222,186)
}

static func _visible(ui, image: Texture2D, dest: Rect2, src: Rect2, jamb: float) -> void:
	if jamb>=dest.end.x:
		return
	if jamb>dest.position.x:
		var fraction := (jamb-dest.position.x)/dest.size.x
		src = src.grow_individual(-src.size.x*fraction,0,0,0)
		dest = dest.grow_individual(dest.position.x-jamb,0,0,0)
	ui.draw_texture_rect_region(image,dest,src)

static func tulip(ui, center: Vector2, width: float, jamb := -INF) -> void:
	var size := Vector2(width,width*29/48)
	_visible(ui,TULIP,Rect2(center-size*.5,size),Rect2(Vector2.ZERO,TULIP.get_size()),jamb)

static func prop(ui, rect: Rect2, item: String, jamb := -INF) -> void:
	var cell: Rect2 = CELLS[item]
	var dest := fit(rect,cell.size)
	_visible(ui,PROPS,dest,cell,jamb)
	if item in ["half","full","sauce","deep","shallow"]:
		item = "bowl"
	if not TULIPS.has(item):
		return
	var k := dest.size.x/cell.size.x
	for v: Vector3 in TULIPS[item]:
		var pos := dest.position+Vector2(v.x+v.z*.5,v.y+v.z*29/96)*k
		tulip(ui,pos,v.z*k,jamb)

static func vegetable(ui: Control, rect: Rect2, item: String) -> void:
	prop(ui,rect,item)

static func basket(ui: Control, rect: Rect2, items: Array) -> void:
	var cell: Rect2 = CELLS.basket
	var base := fit(rect,cell.size)
	ui.draw_texture_rect_region(PROPS,base,cell)
	if items.is_empty():
		return
	for id in items:
		var offset: float = .32 if items.size()==1 else {"onion":.12,"potato":.35,"carrot":.53}[id]
		prop(ui,Rect2(base.position+base.size*Vector2(offset,.22),base.size*Vector2(.36,.44)),id)
	# Paint the foreground wicker over the lower ends of the produce.
	ui.draw_texture_rect_region(PROPS,Rect2(base.position+Vector2(0,base.size.y*.61),base.size*Vector2(1,.39)),
		Rect2(cell.position+Vector2(0,cell.size.y*.61),cell.size*Vector2(1,.39)))

const SOUP := preload("res://assets/dishes/soup-portions.png")
const SOUP_CELLS := [Rect2(24,87,684,554),Rect2(717,87,724,545),Rect2(1450,98,692,542)]

static func portion(ui: Control, rect: Rect2, item: int) -> void:
	var source: Rect2 = SOUP_CELLS[item]
	ui.draw_texture_rect_region(SOUP,fit(rect,source.size),source)

static func soup_bowl(ui: Control, rect: Rect2, item: int) -> void:
	var bowl := fit(rect,CELLS.bowl.size)
	prop(ui,bowl,"bowl")
	if item>=0:
		portion(ui,Rect2(bowl.position+bowl.size*Vector2(.115,-.02),bowl.size*Vector2(.77,.61)),item)

# Two handle centres in the prop sheet. Level the tray before placing the
# upright bowls so their order stays fixed when the cook turns.
const LEFT_HANDLE := Vector2(35,609)
const RIGHT_HANDLE := Vector2(223,568)
const HANDLE_RADIUS := 96.22

static func soup_tray(ui: Control, center: Vector2, scale: float) -> void:
	var cell: Rect2 = CELLS.tray
	var pivot := (LEFT_HANDLE+RIGHT_HANDLE)*.5
	ui.draw_set_transform(center,-(RIGHT_HANDLE-LEFT_HANDLE).angle(),Vector2.ONE*scale)
	ui.draw_texture_rect_region(PROPS,Rect2(cell.position-pivot,cell.size),cell)
	ui.draw_set_transform(center,0.0,Vector2.ONE*scale)
	for i in 3:
		soup_bowl(ui,Rect2(53*(i-1)-27,-22,54,49),i)
	ui.draw_set_transform(Vector2.ZERO)

static func tray(ui: Control, rect: Rect2) -> void:
	soup_tray(ui,rect.get_center(),minf(rect.size.x/250.0,rect.size.y/148.0))
