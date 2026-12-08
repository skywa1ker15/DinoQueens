extends RefCounted
## Builds the result card image and hands it to the Android share sheet.

const UI = preload("res://scripts/ui.gd")
const Board = preload("res://scripts/board.gd")
const CARD_PATH := "user://dinoqueens_share.png"

## Renders a 1080x1350 PNG of the solved board. Returns its absolute path ("" on failure).
static func build_card(app: Control, puzzle, textures: Array, title: String, lines: Array) -> String:
	var vp := SubViewport.new()
	vp.size = Vector2i(1080, 1350)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	app.add_child(vp)
	var root := Control.new()
	root.theme = app.theme
	root.size = Vector2(1080, 1350)
	vp.add_child(root)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/bg/jungle.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.size = root.size
	root.add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.07, 0.05, 0.2, 0.5)
	shade.size = root.size
	root.add_child(shade)
	var logo := UI.image(load("res://assets/ui/logo.png"), 10)
	logo.position = Vector2(240, 20)
	logo.size = Vector2(600, 250)
	root.add_child(logo)
	var head := UI.label(title, 64, UI.GOLD, 14)
	head.position = Vector2(0, 268)
	head.size = Vector2(1080, 80)
	root.add_child(head)
	var board = Board.new()
	board.interactive = false
	board.patterns = Save.flag("patterns")
	board.setup(puzzle, textures)
	board.position = Vector2(150, 360)
	board.size = Vector2(780, 780)
	root.add_child(board)
	board.show_solved()
	var y := 1160.0
	for text in lines:
		var l := UI.label(str(text), 54, Color.WHITE, 12)
		l.position = Vector2(0, y)
		l.size = Vector2(1080, 70)
		root.add_child(l)
		y += 76.0
	await app.get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return ""
	if img.save_png(CARD_PATH) != OK:
		return ""
	return ProjectSettings.globalize_path(CARD_PATH)

## Opens the system share sheet. Returns false when sharing is unavailable
## (non-Android platforms), in which case the caller can fall back to the clipboard.
static func share(text: String, image_path: String) -> bool:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return false
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	if activity == null:
		return false
	var Intent = JavaClassWrapper.wrap("android.content.Intent")
	if Intent == null:
		return false
	var intent = Intent.Intent("android.intent.action.SEND")
	if intent == null:
		return false
	intent.putExtra("android.intent.extra.TEXT", text)
	var with_image := false
	if image_path != "":
		var FileClass = JavaClassWrapper.wrap("java.io.File")
		var Provider = JavaClassWrapper.wrap("androidx.core.content.FileProvider")
		if FileClass != null and Provider != null:
			var file = FileClass.File(image_path)
			var uri = Provider.getUriForFile(activity, str(activity.getPackageName()) + ".fileprovider", file)
			if uri != null and JavaClassWrapper.get_exception() == null:
				intent.putExtra("android.intent.extra.STREAM", uri)
				intent.setType("image/png")
				intent.addFlags(1)  # FLAG_GRANT_READ_URI_PERMISSION
				with_image = true
	if not with_image:
		intent.setType("text/plain")
	var chooser = Intent.createChooser(intent, "Share your result")
	if chooser == null:
		return false
	activity.startActivity(chooser)
	return JavaClassWrapper.get_exception() == null
