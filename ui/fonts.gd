extends RefCounted

const display=preload("res://fonts/beaufort_bold.woff2")
const body=preload("res://fonts/beaufort_regular.woff2")

# Границы видимых символов относительно базовой линии текста.
static func ink_bounds(font,text,n):
	var ts=TextServerManager.get_primary_interface()
	var rid=font.get_rids()[0]
	var bounds=Rect2()
	var pen=0.0
	var first=true
	for i in text.length():
		var glyph=ts.font_get_glyph_index(rid,n,text.unicode_at(i),0)
		for point in ts.font_get_glyph_contours(rid,n,glyph).points:
			var pos=Vector2(pen+point.x,point.y)
			bounds=Rect2(pos,Vector2.ZERO) if first else bounds.expand(pos)
			first=false
		pen+=ts.font_get_glyph_advance(rid,n,glyph).x
	return bounds
