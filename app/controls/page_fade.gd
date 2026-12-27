class_name FMPageFade
extends RefCounted

## How the main menu pages appear and disappear. The screen darkens in
## thirty bands: the middle is the first to light up and the first to go.
const FIELDS := 46
const BAND := 8


static func level(band: int, field: int, leaving: bool) -> int:
	var edge := 14-band if band<15 else band-15
	return clampi(8*(field-14+edge) if leaving else 255-8*(field-edge),0,255)


## `field` counts from the start of the change. `least` keeps a page that is
## already dark from lighting up again.
static func apply(r: FMDuelRaster, field: int, leaving: bool, least := 0) -> void:
	for band in 30:
		var ink := (maxi(least,level(band,field,leaving))>>3)*1057
		if ink==0:
			continue
		if r.hd:
			r.hd.fill(Rect2(0,band*BAND,320,BAND),FMDuelRaster.rgb(ink),FMHdList.Blend.SUBTRACT)
		r.darken(ink,band*BAND*320,(band+1)*BAND*320)
