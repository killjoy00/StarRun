extends Node
## StoreKit 2 and Google Play Billing. Absent on desktop/web.
## The verified store purchase is the authority. The local profile only
## suppresses ads while offline for a previously entitled player.
signal changed
const PRODUCT_ID := "com.rsm.starrun.remove_ads"
var host: Node
var owned := false
var store_ready := false
var checked := false
var busy := false
var localized_price := ""
var product_available := false
var message := "Connecting to the App Store..."
var _iap: Node
var _flow: Object
var play: Object

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and play != null:
		play.refresh()

func _process(_delta: float) -> void:
	if play == null:
		return
	var event: String = play.nextEvent()
	while event != "":
		_play_event(event)
		event = play.nextEvent()

func _play_event(event: String) -> void:
	var payload := event.substr(event.find(":")+1)
	match event.get_slice(":",0):
		"price":
			localized_price = payload
			product_available = not payload.is_empty()
		"owned":
			checked = true
			owned = true
			store_ready = true
			busy = false
			if host._on_remove_ads_entitled():
				if not payload.is_empty():
					play.acknowledge(payload)
				message = "Ads removed. Thanks for supporting Star/Run."
			else:
				message = "Free storage and restore purchases to finish."
		"absent":
			checked = true
			store_ready = true
			busy = false
			_revoke_if_absent([])
			message = "No previous purchase found. One purchase removes banners."
		"pending":
			busy = false
			store_ready = true
			message = "Payment pending. Google Play will confirm when complete."
		"cancel":
			busy = false
			message = "Purchase cancelled."
		"unavailable":
			product_available = false
			if not owned:
				message = "Remove Ads is currently unavailable."
		"retry":
			busy = false
			message = "Restore purchases when online to finish confirming payment."
		_:
			busy = false
			message = "Could not verify purchases. Retry when Google Play is available."
	changed.emit()


func initialize(owner: Node, locally_owned: bool) -> void:
	host = owner
	owned = locally_owned
	if OS.get_name() == "Android":
		if Engine.has_singleton("StarRunBilling"):
			play = Engine.get_singleton("StarRunBilling")
			message = "Checking Google Play purchases…"
			play.refresh()
		else:
			message = "Google Play is unavailable."
		changed.emit()
		return
	if OS.get_name() != "iOS":
		message = "Purchases are available on iPhone."
		changed.emit()
		return
	call_deferred("_start_store")

func _start_store() -> void:
	var path := "res://addons/godot-iap/godot_iap.gd"
	if not ResourceLoader.exists(path):
		message = "StoreKit is not available in this build."
		changed.emit()
		return
	_iap = get_node_or_null("/root/GodotIapPlugin")
	if _iap == null:
		var script: Script = load(path)
		if script == null:
			message = "StoreKit failed to initialize."
			changed.emit()
			return
		_iap = script.new()
		add_child(_iap)
	_iap.purchase_error.connect(_purchase_failed)
	_open_connection()

func _open_connection() -> void:
	if not await _iap.init_connection():
		message = "Could not connect to the App Store. Try again later."
		changed.emit()
		return
	store_ready = true
	# Transaction recovery is authoritative. Never infer ownership from a tap
	# or a product listing. Confirm against Apple before finishing a purchase.
	_flow = _iap.create_purchase_flow({
		"confirm_with_backend": _iap.confirm_on_device_ios({"grant": _grant_verified}),
		"is_consumable": func(_product_id: String) -> bool: return false,
	})
	_flow.purchase_processed.connect(_purchase_processed)
	_fetch_product()
	_recover_entitlement()

func _fetch_product() -> void:
	var types: Script = load("res://addons/godot-iap/types.gd")
	var request: Variant = types.ProductRequest.new()
	request.skus.assign([PRODUCT_ID])
	request.type = types.ProductQueryType.IN_APP
	var products: Array = await _iap.fetch_products(request)
	for product in products:
		if str(product.id) == PRODUCT_ID:
			localized_price = str(product.display_price)
			product_available = not localized_price.is_empty()
			break
	changed.emit()

func _recover_entitlement() -> void:
	var recovered: Variant = await _flow.recover_purchases(true)
	if recovered is Array:
		checked = true
		_revoke_if_absent(recovered)
		message = "Ads removed" if owned else ("One purchase removes banner ads." if product_available else "Remove Ads is not available in the App Store yet.")
	else:
		message = "Unable to verify purchases. Ads remain hidden until the store responds."
	changed.emit()

func _grant_verified(purchase: Dictionary, is_consumable: bool) -> bool:
	if is_consumable or str(purchase.get("productId", "")) != PRODUCT_ID:
		return false
	if str(purchase.get("store", "")) != "apple":
		return false
	owned = true
	# Persist before the SDK finishes its verified transaction.
	if is_instance_valid(host):
		if not bool(host.call("_on_remove_ads_entitled")):
			return false
	message = "Ads removed. Thanks for supporting Star/Run."
	changed.emit()
	return true

# StoreKit's current entitlements omit refunded or revoked purchases. Only a
# *successful* check that does not contain the product at all removes the
# locally cached entitlement; offline, failed or delayed checks keep it.
func _revoke_if_absent(recovered: Array) -> void:
	if not owned:
		return
	for outcome in recovered:
		if outcome is Dictionary:
			var purchase: Variant = outcome.get("purchase", {})
			if purchase is Dictionary and str(purchase.get("productId", "")) == PRODUCT_ID:
				return
	owned = false
	if is_instance_valid(host) and host.has_method("_on_remove_ads_revoked"):
		host.call("_on_remove_ads_revoked")

func _purchase_processed(purchase: Dictionary, status: Object) -> void:
	if str(purchase.get("productId", "")) != PRODUCT_ID:
		return
	busy = false
	if str(status.status) == "entitled":
		message = "Ads removed. Thanks for supporting Star/Run."
	elif str(status.status) in ["invalid", "failed"]:
		message = "Purchase was not completed. You have not been charged by Star/Run."
	changed.emit()

func _purchase_failed(error: Dictionary) -> void:
	busy = false
	var code := str(error.get("code", ""))
	message = "Purchase cancelled." if code.contains("cancel") else "Purchase unavailable. Please try again."
	changed.emit()

func buy() -> void:
	if owned:
		message = "Ads are already removed."
		changed.emit()
		return
	if not store_ready or not product_available or busy:
		return
	busy = true
	if play != null:
		message = "Opening Google Play…"
		changed.emit()
		play.checkout()
		return
	message = "Opening Apple's secure purchase sheet..."
	changed.emit()
	var types: Script = load("res://addons/godot-iap/types.gd")
	var platforms: Variant = types.RequestPurchasePropsByPlatforms.new()
	platforms.apple = types.RequestPurchaseIosProps.new()
	platforms.apple.sku = PRODUCT_ID
	var props: Variant = types.RequestPurchaseProps.in_app(platforms)
	# Completion is sent through the verified purchase flow, not this return.
	await _iap.request_purchase(props)

func restore() -> void:
	if play != null and not busy:
		busy = true
		message = "Checking Google Play purchases…"
		changed.emit()
		play.refresh()
		return
	if not store_ready or busy:
		return
	busy = true
	message = "Checking your Apple purchases..."
	changed.emit()
	var result: Variant = await _iap.restore_purchases()
	if result == null or not bool(result.success):
		message = "Could not restore purchases. Check your Apple Account and try again."
	else:
		var recovered: Variant = await _flow.recover_purchases(true)
		if recovered is Array:
			checked = true
			_revoke_if_absent(recovered)
			message = "Ads removed" if owned else "No prior Remove Ads purchase found."
		else:
			message = "Could not verify previous purchases. Try again."
	busy = false
	changed.emit()

func _exit_tree() -> void:
	if _flow != null and _flow.has_method("dispose"):
		_flow.dispose()
