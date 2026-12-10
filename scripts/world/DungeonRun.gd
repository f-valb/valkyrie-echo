class_name DungeonRun
extends RefCounted

const ENTRY := "rootglass_gallery"
const VAULT := "rootglass_vault"
const FOREST_ENTRANCE := Vector3(3, 0, 17)
const FOREST_RETURN := Vector3(3, 0, 13)
const ROOM_START := Vector3(0, 0, 6)
const WAYSTONE := Vector3(0, 0, -8)
const CHEST := Vector3(0, 0, -7)

var started_ms := 0
var clear_ms := 0
var defeated := 0
var total := 0
var checkpoint := false


static func has_room(zone_id: String) -> bool:
	return zone_id == ENTRY or zone_id == VAULT


func enter_room(zone_id: String, previous_zone: String, encounter_size: int) -> void:
	if not has_room(zone_id):
		return
	if zone_id == ENTRY or not has_room(previous_zone):
		started_ms = Time.get_ticks_msec()
		clear_ms = 0
	checkpoint = zone_id == VAULT
	total = encounter_size
	defeated = 0


func elapsed_ms() -> int:
	return clear_ms if clear_ms > 0 else maxi(1, Time.get_ticks_msec() - started_ms)


func objective() -> String:
	if clear_ms > 0:
		return "Cache claimed · exit to replay"
	if defeated == total:
		return "Approach the cache" if checkpoint else "Activate the waystone"
	return "Defeat the guards · %d/%d" % [defeated, total]


static func format_time(ms: int) -> String:
	var seconds := ms / 1000.0
	return "%02d:%04.1f" % [floori(seconds / 60.0), fmod(seconds, 60.0)]
