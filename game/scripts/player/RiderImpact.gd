class_name RiderImpact
extends RefCounted

enum { GRAZE, LIGHT, HEAVY }
enum Reply { NORMAL, LOW_CUT, REBOUND, DRIVE, LIFT, RETURN }

# The six ticks after the live edge. Rejoin the riding hand at the end.
const FINISH := {
	Reply.LOW_CUT: [46, 15, 15, 47, 1, 1],
	Reply.REBOUND: [13, 59, 14, 46, 15, 47],
	Reply.DRIVE: [14, 14, 46, 46, 15, 47],
	Reply.LIFT: [58, 13, 59, 14, 46, 47],
	Reply.RETURN: [58, 12, 58, 13, 59, 14],
}

# Keep the downhill knee loaded through contact before returning to a tuck.
const GLIDE_FINISH := {
	Reply.LOW_CUT: [70, 83, 83, 71, 72, 77],
	Reply.REBOUND: [82, 69, 81, 69, 82, 70],
	Reply.DRIVE: [70, 70, 83, 71, 71, 72],
	Reply.LIFT: [82, 69, 69, 82, 70, 83],
	Reply.RETURN: [69, 81, 80, 81, 69, 82],
}

# Forward lean, knee compression and separation of the two edges.
const WEIGHT := {
	Reply.LOW_CUT: Vector3(0.095, 0.095, -0.05),
	Reply.REBOUND: Vector3(-0.23, 0.075, -0.12),
	Reply.DRIVE: Vector3(0.16, 0.14, -0.085),
	Reply.LIFT: Vector3(-0.11, -0.05, 0.055),
	Reply.RETURN: Vector3(-0.18, 0.11, -0.16),
}
const STAGGER := [0.0, 0.067, 0.117]
const RECOIL := [0.10, 0.18, 0.27]
const RETAIN := [0.96, 0.85, 0.68]
const IMPULSE := [0.23, 0.88, 1.75]
