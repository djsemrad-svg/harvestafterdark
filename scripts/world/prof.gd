class_name Prof
## Dec 5: a tiny timer for finding lag. While `on` (screenshot mode menubench), sections add their time in usec to
## `t`; the bench prints the totals per frame. Costs one comparison when off.

static var on := false
static var t := {}

static func add(key: String, t0: int) -> int:
	var t1 := Time.get_ticks_usec()
	if on: t[key] = t.get(key, 0) + (t1 - t0)
	return t1
