///|
test "snapshot preserves unknown metadata and every byte count across insertion order" {
  let raw =
    #| {"e":{"file":"首页.js","isEntry":true,"dynamicImports":["x"],"extra":12345678901234567890},"x":{"file":"x.js"}}
  let b = @chunktrail.Build::from_vite(raw)
  let a = { "首页.js": 0L, "x.js": 9223372036854775807L }
  let text = b.snapshot(a)
  assert_eq(text, b.snapshot({ "x.js": 9223372036854775807L, "首页.js": 0L }))
  let (restored, sizes) = @chunktrail.Build::restore(text)
  assert_eq(restored.manifest(), raw)
  assert_eq(restored.snapshot(sizes), text)
  assert_true(restored.trace(["e", "x"], sizes) == b.trace(["e", "x"], a))
}

///|
test "snapshot rejects ambiguous, incomplete or unrecognized data before replay" {
  let b = @chunktrail.Build::from_vite(
    (
      #|{"e":{"file":"a.js","isEntry":true},"x":{"file":"x.js"}}
    ),
  )
  let valid = b.snapshot({ "a.js": 1L, "x.js": 2L })
  for
    bad in [
      valid.replace(old="v1", new="v2"),
      valid.replace(old="\"2\"", new="\"-1\""),
      valid.replace(old="\"x.js\"", new="\"a.js\""),
      valid.replace(old="\"x.js\"", new="\"z.js\""),
      valid + "!",
      valid.replace(old="{", new="{\"other\":0,"),
    ] {
    let failed = try {
      ignore(@chunktrail.Build::restore(bad))
      false
    } catch {
      @chunktrail.Invalid(_) => true
    }
    assert_true(failed)
  }
  for
    sizes in [
      { "a.js": 1L },
      { "a.js": 1L, "x.js": 2L, "extra": 0L },
      { "a.js": -1L, "x.js": 2L },
    ] {
    let failed = try {
      ignore(b.snapshot(sizes))
      false
    } catch {
      @chunktrail.Invalid(_) => true
    }
    assert_true(failed)
  }
  assert_eq(@chunktrail.Build::restore(valid).1["x.js"], 2L)
}
