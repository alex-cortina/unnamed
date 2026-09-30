class_name ElementCatalog
extends RefCounted
## Stable element/slot IDs; shared by rewards, run saves, combat and visuals.

const ELEMENTS: Array[StringName] = [&"fire", &"water", &"cold", &"lightning", &"life", &"holy"]
const SLOTS: Array[StringName] = [&"spell", &"weapon", &"dash"]
const COLORS: Dictionary[StringName, int] = {&"earth": 0xb5a260, &"fire": 0xff6828, &"water": 0x258bff, &"cold": 0x9aefff, &"lightning": 0xc16bff, &"life": 0x7ee352, &"holy": 0xffe5a1}
const TITLES := {
	&"fire": ["Fireball", "Flame Blade", "Flame Dash"],
	&"water": ["Tidal Wave", "Tide Blade", "Surging Dash"],
	&"cold": ["Frost Lance", "Frost Blade", "Winter Dash"],
	&"lightning": ["Chain Lightning", "Storm Blade", "Lightning Dash"],
	&"life": ["Life Pulse", "Siphon Blade", "Renewing Dash"],
	&"holy": ["Smite", "Hallowed Blade", "Guardian Dash"]
}
const DETAILS := {
	&"fire": ["Tap or hold right-click to charge a fireball.\n18 mana + 18/sec charging; damage scales up.", "Sword hits add 12 damage and burn.\nBurn deals 6 damage/sec for 3 seconds.", "Dash through foes for 35 damage and burn.\nLeaves a fiery trail. Costs 8 mana."],
	&"water": ["Send a wide wave that wets and pushes foes.\n30 damage; 20 mana. Right-click.", "Sword hits add 8 damage, wet and push foes.\nEach hit restores 2 mana.", "Dash through foes with a watery surge.\n25 damage, wet and knockback. 8 mana."],
	&"cold": ["Launch an ice lance for 60 damage and chill.\nFreezes wet foes. 24 mana. Right-click.", "Sword hits add 10 damage and chill.\nHitting a wet foe freezes it.", "Leave a burst of frost along your dash.\n25 damage and chill; freezes wet foes. 8 mana."],
	&"lightning": ["Lightning jumps between up to 3 targets.\n75 damage, less per jump. 30 mana. Right-click.", "Sword hits add 10 lightning damage.\nA spark jumps to another nearby enemy.", "Become a streak of lightning as you dash.\n45 damage; double against wet foes. 10 mana."],
	&"life": ["Heal 30 health and pulse for 40 damage.\nHits nearby undead. 35 mana. Right-click.", "Sword hits add 8 damage against undead.\nEach hit restores 4 health.", "Your dash restores 8 health.\nA green trail marks your passage. 12 mana."],
	&"holy": ["Call down a blast of light at your cursor.\n85 area damage. 30 mana. Right-click.", "Consecrate your sword against the undead.\nEach hit adds 20 holy damage.", "Dash gains a 25-health ward for 3 seconds.\nDeals 25 holy damage on contact. 12 mana."]
}

static func color(element: StringName) -> Color:
	var color_hex: int = COLORS.get(element, 0xb5a260)
	return Color.hex(color_hex * 256 + 255)

static func title(element: StringName, slot: StringName) -> String:
	var names: Array = TITLES[element]
	return str(names[SLOTS.find(slot)])

static func description(element: StringName, slot: StringName) -> String:
	var descriptions: Array = DETAILS[element]
	return str(descriptions[SLOTS.find(slot)])
