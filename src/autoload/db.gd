extends Node
## All game content: items, recipes, structures, creatures, lore.

const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
enum B { GREEN, MARSH, FROST, RED, CROWN }
const BIOMES := ["The Greenwood", "The Mire", "Frostpine", "The Redreach", "The Crown"]

## kind: mat food med melee gun bow torch wear use
const ITEMS := {
	"stick": {n = "Stick", d = "Kindling, handles and arrows.", s = 50, k = "mat"},
	"stone": {n = "Stone", d = "Fits the hand.", s = 50, k = "mat"},
	"fibre": {n = "Plant fibre", d = "Twist it into cord.", s = 50, k = "mat"},
	"log": {n = "Log", d = "Fuel and building timber.", s = 30, k = "mat"},
	"resin": {n = "Resin", d = "Sticky and burns for ages. Found in pines.", s = 30, k = "mat"},
	"hide": {n = "Hide", d = "Warm once it is cleaned.", s = 20, k = "mat"},
	"bone": {n = "Bone", d = "Hard and light.", s = 30, k = "mat"},
	"ore": {n = "Iron ore", d = "Smelt it in a furnace.", s = 30, k = "mat"},
	"iron": {n = "Iron bar", d = "The start of anything serious.", s = 30, k = "mat"},
	"sulphur": {n = "Sulphur", d = "Yellow, foul and useful. Common in the Redreach.", s = 30, k = "mat"},
	"charcoal": {n = "Charcoal", d = "What a good fire leaves behind.", s = 30, k = "mat"},
	"powder": {n = "Gunpowder", d = "Keep it dry.", s = 50, k = "mat"},
	"parts": {n = "Gun parts", d = "Springs, pins and a barrel or two.", s = 10, k = "mat"},
	"cloth": {n = "Cloth", d = "Salvaged from the old camps.", s = 30, k = "mat"},
	"husk": {n = "Husk bark", d = "Peeled off a Hollow. It is faintly warm.", s = 30, k = "mat"},
	"core": {n = "Warden's ember", d = "Still burning. A dead beacon would take light from this.", s = 5, k = "mat"},
	"map": {n = "Treasure map", d = "Use it to mark a buried cache on your map.", s = 10, k = "use"},
	"berries": {n = "Berries", d = "Sweet. Mostly water.", s = 20, k = "food", food = 8, water = 6},
	"mushroom": {n = "Mushroom", d = "Edible. Probably.", s = 20, k = "food", food = 7, water = 1},
	"cactus": {n = "Cactus fruit", d = "The Redreach's only kindness.", s = 20, k = "food", food = 6, water = 18},
	"meat": {n = "Raw meat", d = "Cook it first unless you are desperate.", s = 10, k = "food", food = 12, hp = -8},
	"steak": {n = "Cooked meat", d = "Hot, smoky and filling.", s = 10, k = "food", food = 38, hp = 4, warm = 8},
	"stew": {n = "Hunter's stew", d = "Meat and mushrooms. Keeps the cold out for hours.", s = 5, k = "food", food = 60, water = 25, hp = 15, warm = 30},
	"tea": {n = "Berry tea", d = "Warms you from the middle.", s = 5, k = "food", food = 6, water = 40, warm = 25},
	"bandage": {n = "Bandage", d = "Stops things getting worse.", s = 10, k = "med", hp = 35},
	"tonic": {n = "Healer's tonic", d = "Tastes of bark and old coins.", s = 5, k = "med", hp = 80},
	"canteen": {n = "Canteen", d = "Holds four drinks. Fill it at fresh water.", s = 1, k = "canteen", cap = 4},
	"hatchet": {n = "Stone hatchet", d = "Fells trees, slowly.", s = 1, k = "melee", dmg = 22, wood = 1, rate = .62, reach = 2.7, dur = 120},
	"pick": {n = "Stone pick", d = "Breaks rock and ore.", s = 1, k = "melee", dmg = 18, rock = 1, rate = .68, reach = 2.7, dur = 120},
	"spear": {n = "Bone spear", d = "Keeps teeth at a distance.", s = 1, k = "melee", dmg = 38, rate = .75, reach = 3.7, dur = 100},
	"axe": {n = "Iron axe", d = "Bites deep.", s = 1, k = "melee", dmg = 40, wood = 2.4, rate = .6, reach = 2.8, dur = 400},
	"ironpick": {n = "Iron pick", d = "Rock gives up quickly.", s = 1, k = "melee", dmg = 30, rock = 2.4, rate = .64, reach = 2.8, dur = 400},
	"torch": {n = "Torch", d = "Light, a little warmth and something Hollows dislike.", s = 1, k = "melee", dmg = 14, rate = .6, reach = 2.4, dur = 300, light = true},
	"spyglass": {n = "Spyglass", d = "Hold aim to look far. Landmarks you can see get marked on your map.", s = 1, k = "scope"},
	"glider": {n = "Glider", d = "Keep it on you. Press jump again in the air to open it.", s = 1, k = "wear"},
	"cloak": {n = "Hide cloak", d = "Keep it on you to stay warmer.", s = 1, k = "wear", warmth = 9},
	"furs": {n = "Bear furs", d = "Keep them on you. Winter becomes an inconvenience.", s = 1, k = "wear", warmth = 18},
	"bow": {n = "Hunting bow", d = "Quiet. Hold to draw.", s = 1, k = "bow", dmg = 62, ammo = "arrow"},
	"revolver": {n = "Revolver", d = "Six shots, no apologies.", s = 1, k = "gun", dmg = 42, cap = 6, rate = .32, reload = 1.7, ammo = "rounds", spread = .012, kick = 2.6, snd = "revolver", zoom = 62.0},
	"shotgun": {n = "Double barrel", d = "For conversations at close range.", s = 1, k = "gun", dmg = 15, pellets = 9, cap = 2, rate = .4, reload = 1.9, ammo = "shells", spread = .055, kick = 6.0, snd = "shotgun", zoom = 66.0},
	"rifle": {n = "Longwatch rifle", d = "Bolt action. Built for distance.", s = 1, k = "gun", dmg = 120, cap = 5, rate = 1.05, reload = 2.4, ammo = "rounds", spread = .002, kick = 4.4, snd = "rifle", zoom = 24.0},
	"arrow": {n = "Arrow", d = "Often recoverable.", s = 40, k = "ammo"},
	"rounds": {n = "Rounds", d = "Fits the revolver and the rifle.", s = 60, k = "ammo"},
	"shells": {n = "Shells", d = "Fits the double barrel.", s = 40, k = "ammo"},
}

## at: "" anywhere, fire, bench, furnace
const RECIPES := [
	{o = "hatchet", c = {stick = 3, stone = 3, fibre = 2}, at = ""},
	{o = "pick", c = {stick = 3, stone = 4, fibre = 2}, at = ""},
	{o = "torch", c = {stick = 2, fibre = 2, resin = 1}, at = ""},
	{o = "bandage", c = {fibre = 6}, at = ""},
	{o = "bandage", q = 2, c = {cloth = 1}, at = ""},
	{o = "spear", c = {stick = 5, bone = 2, fibre = 3}, at = ""},
	{o = "arrow", q = 6, c = {stick = 3, stone = 2, fibre = 1}, at = ""},
	{o = "steak", c = {meat = 1}, at = "fire"},
	{o = "tea", c = {berries = 4}, at = "fire"},
	{o = "stew", c = {meat = 2, mushroom = 3}, at = "fire"},
	{o = "charcoal", q = 2, c = {log = 1}, at = "fire"},
	{o = "bow", c = {stick = 6, fibre = 8, hide = 1}, at = "bench"},
	{o = "cloak", c = {hide = 5, fibre = 6}, at = "bench"},
	{o = "canteen", c = {hide = 2, resin = 1, fibre = 2}, at = "bench"},
	{o = "tonic", c = {mushroom = 3, berries = 5, resin = 1}, at = "bench"},
	{o = "glider", c = {hide = 4, cloth = 4, stick = 10, fibre = 10}, at = "bench"},
	{o = "spyglass", c = {iron = 2, cloth = 1, resin = 2}, at = "bench"},
	{o = "furs", c = {hide = 14, cloth = 4, bone = 4}, at = "bench"},
	{o = "axe", c = {iron = 3, stick = 3, fibre = 2}, at = "bench"},
	{o = "ironpick", c = {iron = 3, stick = 3, fibre = 2}, at = "bench"},
	{o = "shotgun", c = {parts = 3, iron = 4, log = 1}, at = "bench"},
	{o = "rifle", c = {parts = 5, iron = 6, log = 1, resin = 2}, at = "bench"},
	{o = "powder", q = 4, c = {charcoal = 2, sulphur = 1}, at = "bench"},
	{o = "rounds", q = 6, c = {powder = 2, iron = 1}, at = "bench"},
	{o = "shells", q = 4, c = {powder = 2, iron = 1}, at = "bench"},
	{o = "iron", c = {ore = 2, charcoal = 1}, at = "furnace"},
]
const STATIONS := {"": "By hand", "fire": "Campfire", "bench": "Workbench", "furnace": "Furnace"}

## snap: free, floor, wall, roof
const BUILDS := {
	"campfire": {n = "Campfire", d = "Warmth, cooking and safety. Needs feeding.", c = {stick = 6, stone = 5}, hp = 120, snap = "free"},
	"tent": {n = "Tent", d = "Sleep here. You also wake here if you die.", c = {stick = 8, fibre = 12}, hp = 120, snap = "free"},
	"bench": {n = "Workbench", d = "Unlocks proper crafting.", c = {log = 4, stone = 4}, hp = 250, snap = "free"},
	"furnace": {n = "Furnace", d = "Turns ore into iron.", c = {stone = 20, resin = 4}, hp = 400, snap = "free"},
	"chest": {n = "Chest", d = "Twenty four slots.", c = {log = 3, fibre = 4}, hp = 200, snap = "free"},
	"lamp": {n = "Torch post", d = "Burns all night, every night. Hollows keep clear.", c = {log = 1, resin = 2, fibre = 2}, hp = 100, snap = "free"},
	"barrel": {n = "Rain barrel", d = "Fills when it rains or snows.", c = {log = 4, resin = 2}, hp = 150, snap = "free"},
	"garden": {n = "Berry patch", d = "Fruits every two days. Sleeps through winter.", c = {berries = 6, log = 2, stick = 6}, hp = 80, snap = "free"},
	"spikes": {n = "Spikes", d = "Hurts whatever walks into them.", c = {stick = 10, fibre = 3}, hp = 220, snap = "free"},
	"floor": {n = "Floor", d = "Everything else snaps to it.", c = {log = 3}, hp = 400, snap = "floor"},
	"wall": {n = "Wall", d = "Solid timber.", c = {log = 3}, hp = 500, snap = "wall"},
	"doorway": {n = "Door", d = "Opens for you and nothing else.", c = {log = 3, fibre = 2}, hp = 400, snap = "wall"},
	"window": {n = "Window wall", d = "Something to shoot out of.", c = {log = 3}, hp = 420, snap = "wall"},
	"roof": {n = "Roof", d = "Keeps the weather off.", c = {log = 3, fibre = 4}, hp = 350, snap = "roof"},
	"stairs": {n = "Stairs", d = "Up to the next floor.", c = {log = 4}, hp = 300, snap = "floor"},
}

## ai: prey, beast (attacks when near), hollow
const CREATURES := {
	"rabbit": {n = "Rabbit", hp = 12, spd = 7.5, dmg = 0, ai = "prey", sight = 13, drops = {meat = [1, 1]}, sz = .35},
	"deer": {n = "Deer", hp = 60, spd = 9.5, dmg = 0, ai = "prey", sight = 24, drops = {meat = [2, 4], hide = [1, 2], bone = [0, 2]}, sz = 1.0},
	"goat": {n = "Crag goat", hp = 55, spd = 8.0, dmg = 0, ai = "prey", sight = 18, drops = {meat = [2, 3], hide = [1, 2], bone = [1, 2]}, sz = .8},
	"boar": {n = "Boar", hp = 95, spd = 6.8, dmg = 13, ai = "beast", sight = 9, drops = {meat = [2, 4], hide = [1, 2], bone = [1, 2]}, sz = .8},
	"wolf": {n = "Wolf", hp = 70, spd = 7.6, dmg = 11, ai = "beast", sight = 26, drops = {meat = [1, 2], hide = [1, 2], bone = [1, 2]}, sz = .85},
	"jackal": {n = "Dust jackal", hp = 48, spd = 8.0, dmg = 8, ai = "beast", sight = 24, drops = {meat = [1, 2], hide = [1, 1], bone = [1, 1]}, sz = .7},
	"bear": {n = "Bear", hp = 290, spd = 7.0, dmg = 32, ai = "beast", sight = 15, drops = {meat = [5, 8], hide = [4, 6], bone = [2, 4]}, sz = 1.35},
	"husk": {n = "Hollow husk", hp = 80, spd = 3.6, dmg = 14, ai = "hollow", sight = 34, drops = {husk = [1, 2], cloth = [0, 1]}, sz = 1.0},
	"stalker": {n = "Hollow stalker", hp = 60, spd = 7.0, dmg = 12, ai = "hollow", sight = 40, drops = {husk = [1, 2], bone = [0, 2]}, sz = 1.0},
	"brute": {n = "Hollow brute", hp = 340, spd = 3.3, dmg = 34, ai = "hollow", sight = 34, drops = {husk = [3, 5], resin = [2, 4]}, sz = 1.7},
	"warden": {n = "Warden", hp = 720, spd = 4.6, dmg = 28, ai = "hollow", sight = 60, drops = {core = [1, 1], husk = [4, 6], parts = [1, 2]}, sz = 1.9, boss = true},
	"king": {n = "The Hollow King", hp = 2400, spd = 5.0, dmg = 38, ai = "hollow", sight = 200, drops = {husk = [20, 20]}, sz = 2.8, boss = true},
}
const WARDENS := ["Oldroot, Warden of the Greenwood", "Mother Silt, Warden of the Mire", "Rimejaw, Warden of Frostpine", "Cinderhide, Warden of the Redreach", "Skybreaker, Warden of the Crown"]
const PERKS := [
	["Rootblood", "Maximum health +30"], ["Still water", "Hunger and thirst fall a third slower"],
	["Frostborn", "The cold barely touches you"], ["Long stride", "Maximum stamina +40"], ["Clear eye", "All weapon damage +25%"],
]

const RELICS := [
	["Brass compass", "The needle ignores north. It points at the nearest beacon and has done for ninety years."],
	["Child's kite", "Folded with care. Someone meant to come back for it."],
	["Harbour bell", "Rung for the last boat out. The rope is worn smooth on one side."],
	["Survey plate", "It shows a sixth beacon that was never on any other chart."],
	["Glass eye", "It is warm on the nights the moon is red."],
	["Wedding cup", "Two handles, two names. One has been scratched away."],
	["Miner's canary", "Carved from coal. The beak is polished from being held."],
	["Lamplighter's hook", "They walked beacon to beacon every dusk, whatever the weather."],
	["Hollow mask", "Not a mask. You put it back in the pack quickly."],
	["Star chart", "Half the stars are labelled with the names of islanders."],
	["Seed jar", "Forty kinds of seed. Every one still good."],
	["Tuning fork", "Strike it and every Hollow within a mile goes quiet for one breath."],
]
const PAGES := [
	["Lamplighter's log, first entry", "Five beacons and one Hearth. We keep them lit and the wood stays wood. That is the whole of the job, and the pay is poor."],
	["Lamplighter's log, autumn", "The Mire beacon went out for one night. In the morning there were footprints leading away from the trees. Not towards. Away."],
	["A letter, unsent", "Marta, take the children to the boats. Do not wait for the bell. The trees on the ridge were not there on Tuesday."],
	["Quartermaster's list", "Rounds, short. Shells, short. Resin, plenty. Fire works better than lead, so give the resin to the night watch."],
	["Scratched on a door", "THEY DO NOT LIKE THE LIGHT. THEY ARE NOT AFRAID OF IT. THERE IS A DIFFERENCE."],
	["Surveyor's notebook", "The barrows are older than the beacons. I think the beacons were built because of what was put in the barrows."],
	["Hunter's advice", "Wolves test you before they commit. Stand your ground, back to a rock. Run from a bear and you will only die tired."],
	["Miner's tally", "Good iron in the Crown, sulphur in the Redreach. Lost two men in the deep cut. Did not find them. Heard them, though."],
	["Lamplighter's log, last entry", "Four beacons dark. A Warden stands at each, and each one carries a coal of the old fire in its chest. If you mean to relight them you will have to go and take it."],
	["A page in a careful hand", "With all five lit, the Hearth will open. Light it and he will come himself. He was the first of us to carry the flame, and he will want it back."],
	["Glider maker's note", "Jump from something tall. Open it early. Look where you want to go and not at the ground. That is genuinely all there is to it."],
	["Weather diary", "Every eighth night the moon comes up red. Bar the door, bank the fire and do not answer anyone who knows your name."],
]
const RANKS := ["Castaway", "Wanderer", "Scout", "Pathfinder", "Trailkeeper", "Wayfarer", "Cartographer", "Lamplighter"]

func item_name(id: String) -> String:
	return ITEMS[id].n

func cost_text(c: Dictionary) -> String:
	var p: Array[String] = []
	for k: String in c:
		p.append("%d %s" % [c[k], (ITEMS[k].n as String).to_lower()])
	return ", ".join(p)
