extends Control
## Shop: free coins for an opt-in ad, Pro, the Theme Pack and coin packs.
const UI = preload("res://scripts/ui.gd")

var app = null
var args: Dictionary = {}
var _body: VBoxContainer

func _ready() -> void:
	_body = UI.vbox(18)
	_body.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_body)
	Monetize.changed.connect(_build, CONNECT_DEFERRED)
	Monetize.purchased.connect(_on_purchased)
	_build()

func _on_purchased(id: String) -> void:
	var p: Dictionary = Monetize.product(id)
	if p["kind"] == "coins":
		app._celebrate({"coins": int(p["coins"])})
	else:
		Sfx.play("unlock")
		app.toast("%s unlocked. Thank you for supporting DinoQueens!" % p["name"])

func _build() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	var top := UI.hbox(18)
	var back := UI.icon_button(UI.tex("back"), UI.PURPLE)
	back.pressed.connect(func() -> void: app.go("home"))
	top.add_child(back)
	var title := UI.label("Shop", 64, Color.WHITE, 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UI.chip("coin", str(Save.geti("coins"))))
	_body.add_child(top)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var list := UI.vbox(18)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	# ---- free coins (opt-in ad, a few times a day)
	var left: int = Save.ad_coins_left()
	var free_text := "Come back tomorrow for more"
	if left > 0:
		free_text = ("%d left today" % left) if not Monetize.needs_ad() else ("Watch a short ad  ·  %d left today" % left)
		if not Monetize.can_reward():
			free_text = "No ad is ready right now. Try again in a moment."
	var free := _row("FreeCoins", "coin", "+%d free coins" % Save.AD_COINS, free_text,
		"CLAIM" if not Monetize.needs_ad() else "WATCH", left > 0 and Monetize.can_reward(), true)
	free.pressed.connect(func() -> void:
		Monetize.reward(func() -> void:
			var r: Dictionary = Save.claim_ad_coins()
			if not r.is_empty():
				app._celebrate(r)
			_build.call_deferred()))
	list.add_child(free.get_meta("card"))

	if not Monetize.store_ready():
		list.add_child(UI.wrap_label("Purchases are available in the Google Play version when the Play Store can be reached.", 34, 940, UI.CREAM))
	for p in Monetize.PRODUCTS:
		var owned: bool = Monetize.owns(p["id"])
		var cost: String = Monetize.price(p["id"])
		var icon: String = "coin" if p["kind"] == "coins" else ("star" if p["kind"] == "pro" else "l_brush")
		var b := _row("Buy_" + p["id"], icon, p["name"], p["text"], "OWNED" if owned else (cost if cost != "" else "-"),
			not owned and cost != "", p["kind"] != "coins")
		b.pressed.connect(func() -> void: Monetize.buy(p["id"]))
		list.add_child(b.get_meta("card"))

	var restore := UI.button("Restore purchases", UI.SLATE, 40)
	restore.name = "RestoreBtn"
	restore.disabled = not Monetize.store_ready()
	restore.pressed.connect(func() -> void:
		Monetize.restore()
		app.toast("Checking your Google Play purchases..."))
	list.add_child(restore)
	list.add_child(UI.wrap_label("Payments are handled by Google Play. Ads only play when you choose to watch one.", 28, 940, UI.CREAM))

## One shop line: icon, two lines of text and an action button (returned; the card is in its meta).
func _row(node_name: String, icon: String, title: String, sub: String, action: String, enabled: bool, primary: bool) -> Button:
	var card := UI.panel(UI.PANEL, 44, 26)
	var h := UI.hbox(22)
	card.add_child(h)
	h.add_child(UI.tile(icon, 110) if icon.begins_with("l_") else UI.image(UI.tex(icon), 110))
	var t := UI.vbox(6)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_l := UI.label(title, 44, Color.WHITE, 14)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.add_child(name_l)
	var sub_l := UI.wrap_label(sub, 30, 520, UI.CREAM)
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.add_child(sub_l)
	h.add_child(t)
	var b := UI.button(action, UI.GREEN if primary else UI.GOLD.darkened(0.3), 40)
	b.name = node_name
	b.custom_minimum_size = Vector2(260, 120)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not enabled
	if not enabled:
		b.modulate.a = 0.55
	b.set_meta("card", card)
	h.add_child(b)
	return b
