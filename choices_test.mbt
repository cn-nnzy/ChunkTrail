///|
test "discover nested choices only after loading their parent" {
  let b = demo()
  let sizes = { "h.js": 10L, "a.js": 1L, "c.js": 2L, "c.css": 3L }
  let cold = b.choices([], Map([]))
  assert_eq(cold.map(c => c.target), ["home"])
  assert_eq(cold[0].declared_by, None)
  assert_eq(b.choices(["home"], sizes).map(c => c.target), ["a", "b"])
  let options = b.choices(["home", "a"], sizes)
  assert_eq(options.map(c => c.target), ["a", "b", "nested"])
  assert_eq(options.map(c => c.loaded), [true, false, false])
  assert_eq(options[2].declared_by, Some("common"))
}

///|
test "a static and dynamic import of one target remains available" {
  let b = @chunktrail.Build::from_vite(
    (
      #|{"a":{"file":"a.js","isEntry":true,"imports":["z"],"dynamicImports":["z"]},"z":{"file":"z.js","dynamicImports":["z"]}}
    ),
  )
  let options = b.choices(["a"], { "a.js": 3L, "z.js": 0L })
  assert_eq(options.length(), 1)
  assert_true(options[0].loaded)
  assert_eq(options[0].declared_by, Some("a"))
}
