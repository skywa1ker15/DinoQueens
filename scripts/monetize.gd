extends Node
## Income layer: opt-in rewarded ads and Google Play purchases.
## Talks to the native "DinoMonetize" bridge when it exists (Android builds); everywhere
## else ads and the store simply report "not available" and the game hides those offers.
## There are no banners or forced ads: an ad only ever plays after the player asks for one.

signal changed            ## prices, ownership or ad readiness changed
signal purchased(id)      ## a product was delivered

## Google's public demo IDs. They always serve test ads and never earn money.
const TEST_APP_ID := "ca-app-pub-3940256099942544~3347511713"
const TEST_REWARDED := "ca-app-pub-3940256099942544/5224354917"

## Product IDs must exist under the same names in Play Console > Monetise > In-app products.
const PRODUCTS := [
	{"id": "pro_unlock", "kind": "pro", "name": "DinoQueens Pro",
		"text": "Every reward without watching ads, double Daily Gift coins. One-time purchase."},
	{"id": "theme_pack", "kind": "themes", "name": "Theme Pack",
		"text": "All board themes, plus the exclusive Royal and Galaxy themes."},
	{"id": "coins_500", "kind": "coins", "coins": 500, "name": "Pouch of Coins", "text": "500 coins"},
	{"id": "coins_1500", "kind": "coins", "coins": 1500, "name": "Sack of Coins", "text": "1,500 coins"},
	{"id": "coins_4000", "kind": "coins", "coins": 4000, "name": "Chest of Coins", "text": "4,000 coins"},
]
const OK := 0
const USER_CANCELED := 1
const ALREADY_OWNED := 7

var busy: bool = false          ## an ad or purchase sheet is on screen
var _plugin: Object = null
var _mock: bool = false
var _prices := {}
var _store_ready: bool = false
var _ads_started: bool = false
var _ad_ready: bool = false
var _on_reward: Callable = Callable()
var _retry: float = 30.0
var _consuming := {}            ## purchase token -> product id

func _ready() -> void:
	if Engine.has_singleton("DinoMonetize"):
		_plugin = Engine.get_singleton("DinoMonetize")
		for sig in ["consent_done", "ads_initialized", "rewarded_loaded", "rewarded_failed", "rewarded_closed",
				"billing_connected", "billing_failed", "products_loaded", "purchases_loaded", "purchase_updated",
				"purchase_consumed", "purchase_acknowledged"]:
			_plugin.connect(sig, Callable(self, "_on_" + sig))
		_plugin.billingConnect()
		if not Save.flag("pro"):
			_plugin.requestConsent()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and _plugin != null and not busy:
		if _store_ready:
			_plugin.queryPurchases()   # picks up pending purchases that completed meanwhile
		else:
			_plugin.billingConnect()

## Test double for tools/playtest.gd. Refused outside the editor so it can never ship.
func enable_mock() -> void:
	if OS.has_feature("editor"):
		_mock = true
		for p in PRODUCTS:
			_prices[p["id"]] = "TEST"
		changed.emit()

func product(id: String) -> Dictionary:
	for p in PRODUCTS:
		if p["id"] == id:
			return p
	return {}

func using_test_ids() -> bool:
	return rewarded_unit() == TEST_REWARDED or str(ProjectSettings.get_setting("monetize/admob_app_id", TEST_APP_ID)) == TEST_APP_ID

func rewarded_unit() -> String:
	return str(ProjectSettings.get_setting("monetize/rewarded_unit_id", TEST_REWARDED))

# ----------------------------------------------------------------- rewarded ads

## True when a reward can be given right now: a loaded ad, or Pro (no ad needed).
func can_reward() -> bool:
	return Save.flag("pro") or _ad_ready or _mock

## Label helper: Pro players get the reward directly.
func needs_ad() -> bool:
	return not Save.flag("pro")

## Plays a rewarded ad (skipped for Pro) and calls `on_reward` only if it was earned.
func reward(on_reward: Callable) -> void:
	if busy:
		return
	if Save.flag("pro") or _mock:
		on_reward.call()
		return
	if not _ad_ready or _plugin == null:
		return
	busy = true
	_ad_ready = false
	_on_reward = on_reward
	_plugin.showRewarded()

func _on_consent_done(can_request: bool, _error: String) -> void:
	if can_request and not _ads_started:
		_ads_started = true
		_plugin.initAds()
	changed.emit()

func _on_ads_initialized() -> void:
	_plugin.loadRewarded(rewarded_unit())

func _on_rewarded_loaded() -> void:
	_ad_ready = true
	_retry = 30.0
	changed.emit()

func _on_rewarded_failed(_message: String) -> void:
	_ad_ready = false
	changed.emit()
	await get_tree().create_timer(_retry).timeout
	_retry = minf(_retry * 2.0, 480.0)
	if not _ad_ready and not Save.flag("pro"):
		_plugin.loadRewarded(rewarded_unit())

func _on_rewarded_closed(earned: bool) -> void:
	busy = false
	var cb := _on_reward
	_on_reward = Callable()
	if earned and cb.is_valid():
		cb.call()
	if not Save.flag("pro"):
		_plugin.loadRewarded(rewarded_unit())
	changed.emit()

func privacy_options_required() -> bool:
	return _plugin != null and _plugin.privacyOptionsRequired()

func show_privacy_options() -> void:
	if _plugin != null:
		_plugin.showPrivacyOptions()

# ------------------------------------------------------------------- purchases

func store_ready() -> bool:
	return _store_ready or _mock

## Localised price from Google Play, or "" while it is unknown.
func price(id: String) -> String:
	return str(_prices.get(id, ""))

func owns(id: String) -> bool:
	match str(product(id).get("kind", "")):
		"pro": return Save.flag("pro")
		"themes": return Save.flag("theme_pack")
	return false

func buy(id: String) -> void:
	if busy or price(id) == "" or owns(id):
		return
	if _mock:
		_deliver(id)
		return
	busy = true
	_plugin.purchase(id)

func restore() -> void:
	if _plugin != null and _store_ready:
		_plugin.queryPurchases()

func _on_billing_connected() -> void:
	_store_ready = true
	var ids := PackedStringArray()
	for p in PRODUCTS:
		ids.append(p["id"])
	_plugin.queryProducts(ids)
	_plugin.queryPurchases()
	changed.emit()

func _on_billing_failed(_code: int) -> void:
	_store_ready = false
	changed.emit()

func _on_products_loaded(code: int, json: String) -> void:
	var list = JSON.parse_string(json)
	if code == OK and list is Array:
		for item in list:
			if str(item.get("price", "")) != "":
				_prices[str(item["id"])] = str(item["price"])
	changed.emit()

## Full list of what the account owns: the source of truth for Pro and the Theme Pack.
func _on_purchases_loaded(code: int, json: String) -> void:
	var list = JSON.parse_string(json)
	if code != OK or not (list is Array):
		return
	var owned := {}
	for p in list:
		if bool(p.get("purchased", false)):
			for id in p.get("ids", []):
				owned[str(id)] = true
	_handle(list)
	for p in PRODUCTS:
		var key := _flag_of(p)
		if key != "" and Save.flag(key) != owned.has(p["id"]):
			Save.data[key] = owned.has(p["id"])   # also takes it back after a refund
			Save.flush()
	changed.emit()

func _on_purchase_updated(code: int, json: String) -> void:
	busy = false
	var list = JSON.parse_string(json)
	if code == OK and list is Array:
		_handle(list)
	elif code == ALREADY_OWNED:
		restore()
	elif code != USER_CANCELED:
		_toast("The purchase did not go through. You have not been charged.")
	changed.emit()

func _handle(list: Array) -> void:
	for p in list:
		var token := str(p.get("token", ""))
		if not bool(p.get("purchased", false)):
			_toast("Your purchase is pending. It will arrive as soon as the payment clears.")
			continue
		for id in p.get("ids", []):
			var prod := product(str(id))
			if prod.is_empty():
				continue
			if prod["kind"] == "coins":
				if not _consuming.has(token):   # coins are handed over once Google confirms the consume
					_consuming[token] = prod["id"]
					_plugin.consume(token)
			else:
				if not owns(prod["id"]):
					_deliver(prod["id"])
				if not bool(p.get("acknowledged", false)):
					_plugin.acknowledge(token)

func _on_purchase_consumed(code: int, token: String) -> void:
	var id := str(_consuming.get(token, ""))
	_consuming.erase(token)
	if code == OK and id != "":
		_deliver(id)

func _on_purchase_acknowledged(_code: int, _token: String) -> void:
	pass   # an unacknowledged purchase is picked up again by the next queryPurchases

func _flag_of(prod: Dictionary) -> String:
	match str(prod.get("kind", "")):
		"pro": return "pro"
		"themes": return "theme_pack"
	return ""

func _deliver(id: String) -> void:
	var prod := product(id)
	if prod.is_empty():
		return
	if prod["kind"] == "coins":
		Save.grant({"coins": int(prod["coins"])})
	else:
		Save.data[_flag_of(prod)] = true
		Save.flush()
	purchased.emit(id)
	changed.emit()

func _toast(text: String) -> void:
	var app := get_tree().current_scene
	if app != null and app.has_method("toast"):
		app.toast(text)
