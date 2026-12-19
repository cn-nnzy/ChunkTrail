///|
test "forecast agrees with independent traces and forgets paid files" {
  let b = demo()
  let sizes = {
    "h.js": 10L,
    "a.js": 5L,
    "b.js": 3L,
    "c.js": 7L,
    "c.css": 2L,
    "n.js": 1L,
  }
  for prefix in [[], ["home"], ["home", "a"], ["home", "a", "b"]] {
    for f in b.forecast(prefix, sizes) {
      let step = b.trace(prefix + [f.target], sizes)[prefix.length()]
      assert_eq(f.bytes, step.bytes)
      assert_eq(f.exclusive_bytes + f.shared_bytes, f.bytes)
      let files = step.added.map(c => c.file)
      files.sort()
      assert_eq(f.files, files)
    }
  }
  assert_eq(b.forecast(["home"], sizes).map(f => f.shared_bytes), [9L, 9L])
  assert_eq(b.forecast(["home", "a"], sizes).map(f => f.bytes), [0L, 3L, 1L])
}

///|
test "independent cold entries sharing CSS and cyclic duplicate edges" {
  let b = @chunktrail.Build::from_vite(
    (
      #|{"x":{"file":"x.js","isEntry":true,"imports":["x","x"],"css":["a.css","a.css"]},"y":{"file":"y.js","isEntry":true,"css":["a.css"]}}
    ),
  )
  let list = b.forecast([], { "x.js": 1L, "y.js": 2L, "a.css": 3L })
  assert_eq(list.map(f => f.exclusive_bytes), [1L, 2L])
  assert_eq(list.map(f => f.shared_bytes), [3L, 3L])
}

///|
test "forecast rejects unknown sizes and overflow including prefix" {
  let build = demo()
  for
    sizes in [
      { "h.js": 1L },
      {
        "h.js": 9223372036854775807L,
        "a.js": 1L,
        "b.js": 1L,
        "c.js": 1L,
        "c.css": 1L,
      },
    ] {
    let failed = try {
      ignore(build.forecast(["home"], sizes))
      false
    } catch {
      @chunktrail.Invalid(_) => true
    }
    assert_true(failed)
  }
}
