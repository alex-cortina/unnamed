class_name HeavySwing
extends RefCounted
## One of the sword's whole-body swings (WandererSkinned: the combo's heavy swings, the dash attack, the special):
## its clip, and its timings, in seconds into its clip at its own pace (see WandererSkinned.heavy_tick).

var clip: AnimClip
var start := 0.0
var free := 0.0
var chain := 0.0
var freeze := 0.0
var hold := 0.0
var strike := Vector2.ZERO
var peak := 0.0
var startup := 0.0
var speed := 1.0              # how fast its clip plays (against its own pace) ...
var recover := 0.0            # ... and after its held stance (0: as fast)
var lunge := 0.0              # m it pushes him forward (on top of its clip's own steps) ...
var lunge_t := Vector2.ZERO   # ... eased over these seconds into its clip
