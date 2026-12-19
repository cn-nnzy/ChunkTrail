///|
test "earlier dependency hidden by equal totals, hashed names change" {
  let candidate = @chunktrail.Build::from_vite(
    (
      #|{"home":{"file":"new.js","isEntry":true,"imports":["shared"],"dynamicImports":["a"]},"shared":{"file":"shared.js","css":["s.css"]},"a":{"file":"a.js","imports":["shared"]}}
    ),
  )
  let baseline = demo()
  let a = { "h.js": 1L, "c.js": 5L, "c.css": 3L, "a.js": 2L }
  let b = { "new.js": 1L, "shared.js": 5L, "s.css": 3L, "a.js": 2L }
  let keys = ["home", "a", "a"]
  let change = baseline.compare(candidate, keys, a, b)
  assert_eq(change.delta, 0L)
  assert_eq(change.peak_extra_bytes, 8L)
  assert_eq(change.steps.map(s => s.delta), [8L, -8L, 0L])
  assert_eq(change.steps[0].after.added[2].via, ["home", "shared"])
  assert_eq(candidate.compare(baseline, keys, b, a).peak_extra_bytes, 0L)
}

///|
test "same build, opposite limits and no signed wraparound" {
  let b = demo()
  let zero = { "h.js": 0L }
  let max = { "h.js": 9223372036854775807L }
  assert_eq(b.compare(b, ["home"], max, max).delta, 0L)
  assert_eq(b.compare(b, ["home"], max, zero).delta, -9223372036854775807L)
  assert_eq(b.compare(b, ["home"], zero, max).delta, 9223372036854775807L)
}

///|
test "reject a journey unavailable on either side" {
  let b = demo()
  let empty = @chunktrail.Build::from_vite(
    (
      #|{"home":{"file":"h.js","isEntry":true}}
    ),
  )
  let sizes = { "h.js": 0L, "c.js": 2L, "a.js": 1L, "c.css": 3L }
  for (left, right, side) in [(b, empty, "candidate"), (empty, b, "baseline")] {
    let reason = try {
      ignore(left.compare(right, ["home", "a"], sizes, sizes))
      ""
    } catch {
      @chunktrail.Invalid(message) => message
    }
    assert_true(reason.has_prefix(side))
  }
}
