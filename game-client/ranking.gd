extends RefCounted

# Local progression only. Never send these values as competitive standings.
const SAVE_PATH := "user://ranking.cfg"
const HISTORY_LIMIT := 50
var rating: int = 1000
var history: Array = []

func _init() -> void:
	var profile := ConfigFile.new()
	var err := profile.load(SAVE_PATH)
	if err == ERR_FILE_NOT_FOUND:
		return
	if err != OK:
		push_warning("Falha ao carregar ranking local: " + error_string(err))
		return
	var points: Variant = profile.get_value("local", "rating", rating)
	if points is int:
		rating = maxi(0, points)
	var matches: Variant = profile.get_value("local", "history", [])
	if matches is Array:
		for entry in matches:
			if entry is Dictionary:
				history.append(entry)
			if history.size() >= HISTORY_LIMIT:
				break

func finish(won: bool, kills: int) -> void:
	var previous := rating
	kills = maxi(0, kills)
	# Reward a win and up to five eliminations, with a floor of zero.
	rating = maxi(0, previous + (25 if won else -10) + 2 * mini(kills, 5))
	history.push_front({
		"timestamp": int(Time.get_unix_time_from_system()),
		"won": won,
		"kills": kills,
		"delta": rating - previous,
		"rating": rating
	})
	if history.size() > HISTORY_LIMIT:
		history.pop_back()
	var profile := ConfigFile.new()
	profile.set_value("local", "rating", rating)
	profile.set_value("local", "history", history)
	var err := profile.save(SAVE_PATH)
	if err != OK:
		push_warning("Falha ao salvar ranking local: " + error_string(err))
