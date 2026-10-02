class_name RoomLayouts
extends RefCounted
## The prison run's rooms 2 to 7, each its own shape (the user's plan, 2026-10-02: bigger and a little more complex
## room by room, never a maze): 2 a wide hall, 3 an L, 4 a pillar hall, 5 a cross, 6 two rooms joined by a short
## neck, 7 a ring round a big middle block. Room 1 is the square prison (its own art: low_poly_prison.gd).
## A layout is in world metres, the stage unturned: the run goes from its entry gate on the +x side to its exit gate
## on the -x side (as the square rooms' gates lie in the world), z across. Its floor is the union of `floors` (each
## edge on whole metres, neighbours sharing their edges); `blocks` stand on it (pillars, the middle block: walls to
## walk round); the gates are gaps in the outer wall, GATE_WIDTH wide, at `entry` and `exit` (points on the wall).

const GATE_WIDTH := 3.0


class Layout:
	var floors: Array[Rect2] = []
	var blocks: Array[Rect2] = []
	var entry := Vector2.ZERO   # (x, z) on the +x wall
	var exit := Vector2.ZERO    # (x, z) on the -x wall
	var reward := Vector2.ZERO  # where the room's crystal appears when it is cleared (open floor)


## The layout of prison room `room` (2 to 7), or null (room 1: the square prison).
static func for_room(room: int) -> Layout:
	var l := Layout.new()
	match room:
		2:  # a wide hall
			l.floors = [Rect2(-6, -10, 12, 20)]
			l.entry = Vector2(6, 0)
			l.exit = Vector2(-6, 0)
			l.reward = Vector2(0, 0)
		3:  # an L: in at the bottom of its foot, out at the top of its long arm
			l.floors = [Rect2(-9, -8, 18, 8), Rect2(0, 0, 9, 9)]
			l.entry = Vector2(9, 4.5)
			l.exit = Vector2(-9, -4)
			l.reward = Vector2(2, -2)
		4:  # a pillar hall: five pillars, two, one, two
			l.floors = [Rect2(-9, -9, 18, 18)]
			l.blocks = [Rect2(-5.2, -5.2, 1.4, 1.4), Rect2(-5.2, 3.8, 1.4, 1.4), Rect2(-0.7, -0.7, 1.4, 1.4),
				Rect2(3.8, -5.2, 1.4, 1.4), Rect2(3.8, 3.8, 1.4, 1.4)]
			l.entry = Vector2(9, 0)
			l.exit = Vector2(-9, 0)
			l.reward = Vector2(-3, 0)
		5:  # a cross: a long middle, an arm out each end to the gates
			l.floors = [Rect2(-6, -11, 12, 22), Rect2(-11, -4, 5, 8), Rect2(6, -4, 5, 8)]
			l.entry = Vector2(11, 0)
			l.exit = Vector2(-11, 0)
			l.reward = Vector2(0, 0)
		6:  # two rooms joined by a short neck
			l.floors = [Rect2(3, -8, 9, 16), Rect2(-3, -3, 6, 6), Rect2(-12, -8, 9, 16)]
			l.entry = Vector2(12, 0)
			l.exit = Vector2(-12, 0)
			l.reward = Vector2(-7.5, 0)
		7:  # a ring round a big middle block
			l.floors = [Rect2(-11, -11, 22, 22)]
			l.blocks = [Rect2(-4, -4, 8, 8)]
			l.entry = Vector2(11, 0)
			l.exit = Vector2(-11, 0)
			l.reward = Vector2(-7.5, 0)
		_:
			return null
	return l
