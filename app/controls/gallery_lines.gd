extends RefCounted

## One pixel wide, added to the picture. Colours run along the longer side.
static func line(r: FMDuelRaster, a: Vector2i, b: Vector2i, from: int, to: int) -> void:
	if r.hd:
		r.hd.line(Vector2(a),Vector2(b),Color8(from&255,from>>8&255,from>>16),Color8(to&255,to>>8&255,to>>16))
	var d := b-a
	var steps := maxi(absi(d.x),absi(d.y))
	# Lines too long for the console are not drawn at all.
	if absi(d.x)>=1024 or absi(d.y)>=512:
		return
	if b.x<a.x:
		var c := a
		a = b
		b = c
		d = -d
		var ink := from
		from = to
		to = ink
	if steps==0:
		steps = 1
	# Steps round away from zero, and a tie goes to the lower side.
	var rise := ((d.y<<32)+signi(d.y)*(steps-1))/steps
	var run := ((d.x<<32)+signi(d.x)*(steps-1))/steps
	var red := from&255
	var green := from>>8&255
	var blue := from>>16
	var dr := (((to&255)-red)<<12)/steps
	var dg := (((to>>8&255)-green)<<12)/steps
	var db := (((to>>16)-blue)<<12)/steps
	red = (red<<12)+2048
	green = (green<<12)+2048
	blue = (blue<<12)+2048
	# Only the visible stretch.
	var first := 0
	var last := steps if d else 0
	if run>0:
		first = maxi(first,ceili((-a.x-0.5)*4294967296.0/run)-1)
		last = mini(last,floori((320.5-a.x)*4294967296.0/run)+1)
	if rise>0:
		first = maxi(first,ceili((-a.y-0.5)*4294967296.0/rise)-1)
		last = mini(last,floori((240.5-a.y)*4294967296.0/rise)+1)
	elif rise<0:
		first = maxi(first,ceili((240.5-a.y)*4294967296.0/rise)-1)
		last = mini(last,floori((-a.y-0.5)*4294967296.0/rise)+1)
	for i in range(maxi(0,first),last+1):
		var x := a.x+((i*run+2147482624)>>32)
		var y := a.y+((i*rise+(2147482624 if rise<0 else 2147483648))>>32)
		if x<0 or x>=320 or y<0 or y>=240:
			continue
		var grain: int = r._dither[(y&3)*4+(x&3)]
		var spot := r.pixels[y*320+x]
		r.pixels[y*320+x] = mini(31,(spot&31)+(clampi(((red+i*dr)>>12)+grain,0,255)>>3)) \
			| mini(31,(spot>>5&31)+(clampi(((green+i*dg)>>12)+grain,0,255)>>3))<<5 \
			| mini(31,(spot>>10&31)+(clampi(((blue+i*db)>>12)+grain,0,255)>>3))<<10
