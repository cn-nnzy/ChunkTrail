///|
test "shift, removal, addition and size changes retain exact file totals" {
  let old = demo()
  let fresh = @chunktrail.Build::from_vite(
    (
      #|{"home":{"file":"h.js","isEntry":true,"css":["c.css"],"dynamicImports":["a"]},"a":{"file":"new.js","imports":["common"]},"common":{"file":"c.js"}}
    ),
  )
  let a = { "h.js": 1L, "a.js": 3L, "c.js": 7L, "c.css": 2L }
  let b = { "h.js": 5L, "new.js": 3L, "c.js": 7L, "c.css": 2L }
  let keys = ["home", "a", "a"]
  let report = old.compare(fresh, keys, a, b)
  let files = report.file_changes()
  assert_eq(files.map(f => f.file), ["a.js", "c.css", "h.js", "new.js"])
  assert_eq(files.map(f => f.delta), [-3L, 0L, 4L, 3L])
  assert_eq(files[1].before.unwrap().step, 2)
  assert_eq(files[1].after.unwrap().step, 1)
  assert_true(files[0].after is None && files[3].before is None)
  assert_eq(files.fold(init=0L, fn(sum, f) { sum + f.delta }), report.delta)
  assert_true(old.compare(old, keys, a, a).file_changes().is_empty())
  assert_eq(fresh.compare(old, keys, b, a).file_changes().map(f => f.delta), [
    3L, 0L, -4L, -3L,
  ])
}

///|
test "path-only changes and zero byte additions survive filtering" {
  let old = @chunktrail.Build::from_vite(
    (
      #|{"e":{"file":"e.js","isEntry":true,"imports":["x"]},"x":{"file":"x.js"}}
    ),
  )
  let fresh = @chunktrail.Build::from_vite(
    (
      #|{"e":{"file":"e.js","isEntry":true,"imports":["y"]},"y":{"file":"x.js","css":["z.css"]}}
    ),
  )
  let sizes = { "e.js": 1L, "x.js": 2L, "z.css": 0L }
  let result = old.compare(fresh, ["e"], sizes, sizes)
  let files = result.file_changes()
  assert_eq(files.map(f => f.file), ["x.js", "z.css"])
  assert_eq(files.map(f => f.delta), [0L, 0L])
  files[0].before.unwrap().via.push("other")
  assert_eq(result.file_changes()[0].before.unwrap().via, ["e", "x"])
}
