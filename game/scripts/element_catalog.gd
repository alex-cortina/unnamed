class_name ElementCatalog
extends RefCounted
## Stable element/slot IDs; shared by rewards, run saves, combat and visuals.

const ELEMENTS: Array[StringName] = [&"fire", &"water", &"cold", &"lightning", &"life", &"holy"]
const SLOTS: Array[StringName] = [&"spell", &"weapon", &"dash"]
const COLORS: Dictionary[StringName, int] = {&"earth": 0xb5a260, &"fire": 0xff6828, &"water": 0x258bff, &"cold": 0x9aefff, &"lightning": 0xc16bff, &"life": 0x7ee352, &"holy": 0xffe5a1}
## Earth is not a crystal's element (not in ELEMENTS): its spell is the boulder, its blade and dash are in the F1
## menu only.
const TITLES := {
	&"earth": ["Boulder Throw", "Sharpened Blade", "Diamond Form"],
	&"fire": ["Fireball", "Flame Blade", "Phoenix Form"],
	&"water": ["Tidal Wave", "Tidal Blade", "Water Form"],
	&"cold": ["Cold Bolt", "Frost Blade", "Winter Form"],
	&"lightning": ["Lightning Bolt", "Storm Blade", "Lightning Dash"],
	&"life": ["Life Pulse", "Siphon Blade", "Spirit Form"],
	&"holy": ["Smite", "Hallowed Blade", "Seraph Form"]
}
const DETAILS := {
	&"earth": ["Lift a boulder, hold it a second, hurl it. 25 mana, 100 damage.", "Sword hits have a 5% chance to crit.\nA crit does 50% more damage.", "Turn to stone and diamond as you dash.\nDeflects every projectile."],
	&"fire": ["Tap or hold right-click to charge a fireball.\n18 mana + 18/sec charging; damage scales up.", "Sword hits add 12 damage and burn.\nBurn deals 6 damage/sec for 3 seconds.", "Grow wings of fire as you dash:\nfoes you pass catch fire."],
	&"water": ["Gather a wave for 1 s, walking slowly, then send it:\n30 damage; wets foes and carries them 4 m. 25 mana.", "Sword hits add 8 damage and wet foes.\nEach hit restores 2 mana.", "Turn to water as you dash: foes you pass get wet.\nEach dash gives you 2 mana."],
	&"cold": ["Swipe out bolts of ice, back and forth: 20 damage\nand chill each; freezes wet foes. 8 mana. Right-click.", "Sword hits add 10 damage and chill.\nHitting a wet foe freezes it.", "Become frost as you dash: a cold gust hits foes\nnear your path. 20 damage and chill; freezes wet foes.\nA blizzard swirls round you for 1 s more and chills foes in it."],
	&"lightning": ["Call a bolt of lightning down from the sky where you aim:\n20 damage (double on wet foes), jumping to one more. 8 mana.", "Sword hits add 10 lightning damage.\nA spark jumps to another nearby enemy.", "Become a streak of lightning as you dash.\n45 damage; double against wet foes."],
	&"life": ["Heal 30 health and pulse for 40 damage.\nHits nearby undead. 35 mana. Right-click.", "Sword hits add 8 damage against undead.\nEach hit restores 4 health.", "Become a spirit as you dash:\nnothing can hurt you."],
	&"holy": ["Call down a blast of light at your cursor.\n85 area damage and smite. 30 mana. Right-click.", "Each sword hit adds 20 holy damage and smites.\nSmite: a sword falls on the foe after 3 s, 30 damage.", "Become a seraph as you dash: a barrier blocks\n25 damage for 1.5 s. Foes who strike it are smitten.\nOne barrier every 3 s."]
}

## The specials (key Q; each takes the sword special's place): [title, details] for the elements that have one so far.
const SPECIALS := {
	&"lightning": ["Lightning Rod", "Throw your sword where you aim. Lightning strikes it every second:\n25 damage round it (double on wet foes). Attack to call it back to your hand.\nNo sword attacks until it is back. Key E."]
}

## The special spells (the old key E slot; CLAUDE.md, the six slots): [title, details] for the elements that have one so far.
const SPECIAL_SPELLS := {
	&"water": ["Maelstrom", "Cast for 1.2 s, walking very slowly: a whirlpool opens where you aim.\nFor 3 s it pulls foes in and hurts them, then bursts for 70.\nEveryone caught is soaked. 60 mana. Key E."]
}
## The special spells are hidden (2026-10-09, the user's call: the sword special has the key, no special spell slot).
## Maelstrom's code stays, for later; true brings it back to the crystals.
const SPECIAL_SPELLS_ON := false

## The slots in the menus' order, top to bottom (the user's call, 2026-10-09: the F1 menu's columns, the crystal's rows).
const ORDER: Array[StringName] = [&"weapon", &"dash", &"spell", &"special", &"ultimate", &"special_spell"]
## A crystal offers this many of its element's slots at most (the user's call: always three); with more, three at random.
const OFFER := 3


## Every slot an element has (its crystal's pool), in ORDER: weapon, dash, spell, and its special if it has one.
static func slots_of(element: StringName) -> Array[StringName]:
	var slots := SLOTS.duplicate()
	if SPECIALS.has(element):
		slots.append(&"special")
	if SPECIAL_SPELLS_ON and SPECIAL_SPELLS.has(element):
		slots.append(&"special_spell")
	slots.sort_custom(func(a: StringName, b: StringName) -> bool: return ORDER.find(a) < ORDER.find(b))
	return slots


## A crystal's choices: OFFER of the element's slots (all of them if it has no more), picked at random, in ORDER.
## `held` (slot -> the element held there, from ElementalAbilities.held): a slot held by another element is locked, its
## crystals never offer it again (the user's call, 2026-10-11: "once you have a dash or a right click spell, they can't
## be overridden"); the same element's still is (an upgrade). Boulder Throw does not count (it is not held: it can be
## replaced). So a crystal may offer fewer than OFFER, or none.
static func offer(element: StringName, held: Dictionary[StringName, StringName] = {}) -> Array[StringName]:
	var picked: Array[StringName] = []
	for slot in slots_of(element):
		var owner: StringName = held.get(slot, &"")
		if owner == &"" or owner == element:
			picked.append(slot)
	while picked.size() > OFFER:
		picked.remove_at(randi_range(0, picked.size() - 1))
	return picked


static func color(element: StringName) -> Color:
	var color_hex: int = COLORS.get(element, 0xb5a260)
	return Color.hex(color_hex * 256 + 255)

static func title(element: StringName, slot: StringName) -> String:
	if slot == &"special":
		if not SPECIALS.has(element):
			return ""
		var entry: Array = SPECIALS[element]
		return str(entry[0])
	if slot == &"special_spell":
		if not SPECIAL_SPELLS.has(element):
			return ""
		var special: Array = SPECIAL_SPELLS[element]
		return str(special[0])
	var names: Array = TITLES[element]
	return str(names[SLOTS.find(slot)])

static func description(element: StringName, slot: StringName) -> String:
	if slot == &"special":
		if not SPECIALS.has(element):
			return ""
		var entry: Array = SPECIALS[element]
		return str(entry[1])
	if slot == &"special_spell":
		if not SPECIAL_SPELLS.has(element):
			return ""
		var special: Array = SPECIAL_SPELLS[element]
		return str(special[1])
	var descriptions: Array = DETAILS[element]
	return str(descriptions[SLOTS.find(slot)])
