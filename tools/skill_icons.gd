extends SceneTree

# Оригинальные пиктограммы на сетке 64 × 64.
const SYMBOLS={
	"tough":["ed9949","M12 38L16 20 28 25 32 14 36 25 48 20 52 38 43 45 36 40 32 49 28 40 21 45Z M21 29L22 36 28 34Z M43 29L36 34 42 36Z"],
	"challenge":["ee5965","M29 10H35V18A15 15 0 0 1 46 29H54V35H46A15 15 0 0 1 35 46V54H29V46A15 15 0 0 1 18 35H10V29H18A15 15 0 0 1 29 18Z M32 22A10 10 0 1 0 32.1 22Z M32 26L38 32 32 38 26 32Z"],
	"quick":["ffd05a","M41 9L15 35H29L22 55 50 26H35Z"],
	"barrier":["61e2ff","M32 11L50 18Q50 42 32 53Q14 42 14 18Z M32 17L20 22Q20 37 32 46Z"]
}

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/skills"))
	for key in SYMBOLS:
		var parts=SYMBOLS[key]
		var svg='<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 64 64"><circle cx="32" cy="32" r="30" fill="#101929" stroke="#f5cf88" stroke-width="3"/><path fill="#%s" fill-rule="evenodd" d="%s"/></svg>' % parts
		var image=Image.new()
		if image.load_svg_from_string(svg,4)!=OK: quit(1); return
		image.resize(96,96,Image.INTERPOLATE_LANCZOS)
		if image.save_webp("res://art/skills/"+key+".webp",true,.9)!=OK: quit(1); return
	quit()
