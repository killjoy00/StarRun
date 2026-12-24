extends SceneTree
const Cloud = preload("res://scripts/cloud_saves.gd")
func _init() -> void:
	var code := Crypto.new().generate_random_bytes(20).hex_encode()
	var data := Cloud.snapshot({"runs":9,"cores":800,"remove_ads":true,"game_center_synced":{"a":true},"challenge_slots":{"daily":1}},{"wave":3})
	assert(not data.profile.has("remove_ads") and not data.profile.has("game_center_synced"))
	var blob := Cloud.encode(code,data)
	assert(not blob.is_empty() and Cloud.decode(code,blob) == data)
	assert(Cloud.decode(code+"1",blob).is_empty())
	assert(Cloud.decode(code,blob.left(70)+"AA"+blob.substr(72)).is_empty())
	print("Backup integrity and entitlement separation passed")
	quit()
