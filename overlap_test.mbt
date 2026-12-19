///|
test "overlapping dynamic branches charge shared JS and CSS once" {
  let b = @chunktrail.Build::from_vite(
    (
      #|{"e":{"file":"e.js","isEntry":true,"imports":["c"],"dynamicImports":["b","a","b"]},
      #|"a":{"file":"a.js","imports":["c"]},"b":{"file":"b.js","imports":["c"],"css":["x.css"]},
      #|"c":{"file":"c.js","css":["x.css"],"imports":["c"]}}
    ),
  )
  let audit = b.overlap("e", { "e.js": 9L, "c.js": 2L, "x.css": 3L })
  assert_eq(audit.initial_bytes, 14L)
  assert_eq(audit.shared_bytes, 5L)
  assert_eq(audit.files.length(), 2)
  assert_true(audit.already_loaded.is_empty())
  for item in audit.files {
    assert_eq(item.charge.via, ["e", "c"])
    assert_eq(item.needed_by, ["a", "b"])
  }
}

///|
test "distinguish a loaded key from two keys sharing an output" {
  let b = @chunktrail.Build::from_vite(
    (
      #|{"e":{"file":"e.js","isEntry":true,"imports":["a"],"dynamicImports":["a","alias"]},
      #|"a":{"file":"x.js"},"alias":{"file":"x.js"}}
    ),
  )
  let audit = b.overlap("e", { "e.js": 1L, "x.js": 0L })
  assert_eq(audit.already_loaded, ["a"])
  assert_eq(audit.files[0].needed_by, ["a", "alias"])
  assert_eq(audit.shared_bytes, 0L)
}

///|
test "no overlap when sharing starts after the first click" {
  let audit = demo().overlap("home", { "h.js": 10L })
  assert_eq(audit.shared_bytes, 0L)
  assert_true(audit.files.is_empty())
}
