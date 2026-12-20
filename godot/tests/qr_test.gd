## Writes QR codes for a few texts to user://qr_*.png (checked with a decoder outside Godot).
extends SceneTree

func _initialize() -> void:
	var texts := ["hi", "https://alteria-xen.github.io/alteria/pad.html?r=abcde", "https://alteria-xen.github.io/alteria/pad.html?r=abcde&peer=localhost%3A9000&x=" + "y".repeat(200)]
	for i in texts.size():
		var q := QR.make(texts[i])
		var img := q.image(4)
		img.resize(img.get_width() * 8, img.get_height() * 8, Image.INTERPOLATE_NEAREST)
		img.save_png("/tmp/qr_%d.png" % i)
		print("v", q.version)
	quit()
