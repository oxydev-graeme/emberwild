extends Node
## Signal bus. Systems talk through here rather than to each other.
@warning_ignore_start("unused_signal")
signal notice(text: String, icon: String)
signal banner(title: String, sub: String, sound: String)
signal inventory_changed
signal stats_changed
signal open_panel(tab: String)
signal hit_marker(kill: bool, head: bool)
signal player_hurt(dir: Vector3)
signal player_died(cause: String)
signal noise(pos: Vector3, radius: float)
signal season_changed(season: int)
signal new_day(day: int)
signal poi_found(poi: Dictionary)
signal beacon_lit(idx: int)
signal victory
signal read_page(title: String, body: String)
signal structure_changed
