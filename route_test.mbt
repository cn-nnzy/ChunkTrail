///|
test "static detour beats direct dynamic import, even through a cycle" {
  let b = @chunktrail.Build::from_vite(
    (
      #|{"e":{"file":"e.js","isEntry":true,"imports":["x"],"dynamicImports":["z"]},"x":{"file":"x.js","imports":["e","z"]},"z":{"file":"z.js","dynamicImports":["e"]}}
    ),
  )
  let sizes = { "e.js": 1L, "x.js": 2L, "z.js": 3L }
  let route = b.route("e", "z", sizes)
  assert_eq(route.path, ["e", "x", "z"])
  assert_eq(route.actions, ["e"])
  assert_eq(route.steps[0].bytes, 6L)
  assert_eq(b.route("e", "e", sizes).path, ["e"])
}

///|
test "nested target, stable tie and executable witness" {
  let b = demo()
  let sizes = {
    "h.js": 1L,
    "a.js": 8L,
    "b.js": 1L,
    "c.js": 2L,
    "c.css": 3L,
    "n.js": 9L,
  }
  let r = b.route("home", "nested", sizes)
  assert_eq(r.path, ["home", "a", "common", "nested"])
  assert_eq(r.actions, ["home", "a", "nested"])
  assert_true(r.steps == b.trace(r.actions, sizes))
  assert_eq(r.steps.map(s => s.bytes), [1L, 13L, 9L])
}

///|
test "unreachable, unknown, invalid entry and retry" {
  let b = @chunktrail.Build::from_vite(
    (
      #|{"e":{"isEntry":true,"file":"e.js"},"x":{"file":"x.js"}}
    ),
  )
  for pair in [("e", "x"), ("x", "x"), ("e", "?")] {
    let failed = try {
      ignore(b.route(pair.0, pair.1, Map([])))
      false
    } catch {
      @chunktrail.Invalid(_) => true
    }
    assert_true(failed)
  }
  assert_eq(b.route("e", "e", { "e.js": 0L }).actions, ["e"])
}
