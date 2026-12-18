///|
fn demo() -> @chunktrail.Build raise {
  @chunktrail.Build::from_vite(
    (
      #|{"home":{"file":"h.js","isEntry":true,"dynamicImports":["a","b"]},
      #|"a":{"file":"a.js","imports":["common"]},
      #|"b":{"file":"b.js","imports":["common"]},
      #|"common":{"file":"c.js","css":["c.css"],"dynamicImports":["nested"]},
      #|"nested":{"file":"n.js"}}
    ),
  )
}

///|
test "shared files, repeat visits and nested imports" {
  let build = demo()
  let sizes = {
    "h.js": 10L,
    "a.js": 5L,
    "b.js": 3L,
    "c.js": 7L,
    "c.css": 2L,
    "n.js": 1L,
  }
  for pair in [["a", "b"], ["b", "a"]] {
    let steps = build.trace(
      ["home", pair[0], pair[1], pair[0], "nested"],
      sizes,
    )
    assert_eq(steps[0].bytes, 10L)
    assert_eq(steps[1].bytes + steps[2].bytes, 17L)
    assert_eq(steps[3].bytes, 0L)
    assert_eq(steps[4].bytes, 1L)
    assert_eq(steps[1].added[2].via, [pair[0], "common"])
  }
}

///|
test "unavailable targets fail without contaminating later calls" {
  let build = demo()
  let sizes = { "h.js": 0L, "n.js": 1L }
  for
    route in [[], ["a"], ["home", "nested"], ["home", "missing"], ["home", "a"]] {
    let rejected = try {
      ignore(build.trace(route, sizes))
      false
    } catch {
      @chunktrail.Invalid(_) => true
    }
    assert_true(rejected)
  }
  assert_eq(build.trace(["home"], sizes)[0].bytes, 0L)
}

///|
test "sorted traversal of a diamond with a cycle" {
  fn make(order : String) -> @chunktrail.Build raise {
    @chunktrail.Build::from_vite(
      (
        $|{"start":{"isEntry":true,"file":"s.js","imports":\{order}},
        #|"a":{"file":"a.js","imports":["end"]},"b":{"file":"b.js","imports":["end"]},
        #|"end":{"file":"e.js","imports":["start"]}}
      ),
    )
  }
  let sizes = { "s.js": 1L, "a.js": 2L, "b.js": 3L, "e.js": 4L }
  let first = make("[\"b\",\"a\"]").trace(["start"], sizes)
  let second = make("[\"a\",\"b\",\"a\"]").trace(["start"], sizes)
  assert_true(first == second)
  assert_eq(first[0].bytes, 10L)
  assert_eq(first[0].added[3].via, ["start", "a", "end"])
}

///|
test "manifest round trip preserves unmodeled metadata and isolated file lists" {
  let raw = " {\"x\":{\"file\":\"x.mjs\",\"future\":{\"id\":1234567890123456789}}} "
  let build = @chunktrail.Build::from_vite(raw)
  let list = build.files()
  list.push("foreign")
  assert_eq(build.files(), ["x.mjs"])
  assert_eq(@chunktrail.Build::from_vite(build.manifest()).manifest(), raw)
}

///|
test "invalid JSON, duplicate keys, malformed fields and unsafe paths" {
  for
    bad in [
      "{", "{}", "[]", "{\"x\":{\"file\":\"a.js\",\"file\":\"b.js\"}}", "{\"x\":{\"file\":\"../escape.js\"}}",
      "{\"x\":{\"file\":\"C:/x.js\"}}", "{\"x\":{\"file\":\"x.js\",\"css\":[false]}}",
      "{\"x\":{\"file\":\"x.js\",\"imports\":[\"missing\"]}}", "{\"x\":{\"file\":\"x.js\",\"dynamicImports\":null}}",
    ] {
    let rejected = try {
      ignore(@chunktrail.Build::from_vite(bad))
      false
    } catch {
      @chunktrail.Invalid(_) => true
    }
    assert_true(rejected)
  }
}

///|
test "signed size boundaries and cumulative overflow" {
  let build = demo()
  let limit = 9223372036854775807L
  assert_eq(build.trace(["home"], { "h.js": limit })[0].bytes, limit)
  for value in [-1L, 1L] {
    let rejected = try {
      ignore(
        build.trace(["home", "a"], {
          "h.js": limit,
          "a.js": value,
          "c.js": 0L,
          "c.css": 0L,
        }),
      )
      false
    } catch {
      @chunktrail.Invalid(_) => true
    }
    assert_true(rejected)
  }
}

///|
test "repetition preserves the sum across 64 generated session lengths" {
  let build = demo()
  let sizes = { "h.js": 1L, "a.js": 2L, "b.js": 3L, "c.js": 4L, "c.css": 5L }
  for n in 1..<65 {
    let targets = ["home", "a", "b"]
    for i in 0..<n {
      targets.push(if i % 2 == 0 { "a" } else { "b" })
    }
    let steps = build.trace(targets, sizes)
    assert_eq(steps.fold(init=0L, fn(sum, s) { sum + s.bytes }), 15L)
  }
}
