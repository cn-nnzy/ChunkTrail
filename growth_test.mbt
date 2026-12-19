///|
fn limits(
  peak : String,
  total : String,
  step : String,
) -> @chunktrail.GrowthPolicy raise {
  @chunktrail.GrowthPolicy::parse(
    (
      $|{"max_peak_growth":"\{peak}","max_total_growth":"\{total}","steps":[{"target":"home","max_growth":"\{step}"},{"target":"a","max_growth":"\{step}"}]}
    ),
  )
}

///|
test "a peak can fail while total and every individual change pass" {
  let b = demo()
  let old = { "h.js": 10L, "a.js": 10L, "c.js": 2L, "c.css": 1L }
  let fresh = { "h.js": 16L, "a.js": 4L, "c.js": 2L, "c.css": 1L }
  let policy = limits("4", "0", "6")
  let v = b.check_growth(b, policy, old, fresh)
  assert_false(v.passed)
  assert_eq(v.total_growth, 0L)
  assert_eq(v.steps.map(s => s.prefix_excess), [2L, 0L])
  assert_eq(v.steps.map(s => s.excess), [0L, 0L])
  assert_true(b.check_growth(b, limits("6", "0", "6"), old, fresh).passed)
  assert_true(
    policy == @chunktrail.GrowthPolicy::parse(@json.to_json(policy).stringify()),
  )
}

///|
test "per-step regression after an earlier saving and independent net cap" {
  let b = demo()
  let old = { "h.js": 4L, "a.js": 0L, "c.js": 0L, "c.css": 0L }
  let fresh = { "h.js": 0L, "a.js": 7L, "c.js": 0L, "c.css": 0L }
  let v = b.check_growth(b, limits("3", "2", "6"), old, fresh)
  assert_eq(v.total_excess, 1L)
  assert_eq(v.steps[1].excess, 1L)
  assert_eq(v.steps[1].prefix_excess, 0L)
  assert_false(b.check_growth(b, limits("3", "3", "6"), old, fresh).passed)
  assert_false(b.check_growth(b, limits("3", "2", "7"), old, fresh).passed)
}

///|
test "maximum allowance and savings never wrap" {
  let b = demo()
  let max = "9223372036854775807"
  let old = {
    "h.js": 9223372036854775807L,
    "a.js": 0L,
    "c.js": 0L,
    "c.css": 0L,
  }
  let fresh = { "h.js": 0L, "a.js": 0L, "c.js": 0L, "c.css": 0L }
  let v = b.check_growth(b, limits(max, max, max), old, fresh)
  assert_true(v.passed)
  assert_eq(v.total_growth, -9223372036854775807L)
}

///|
test "reject unknown policy keys and non-string limits" {
  let good = @json.to_json(limits("0", "0", "0")).stringify()
  for
    bad in [
      good.replace_all(old="max_growth", new="max_bytes"),
      good.replace_all(old="\"0\"", new="0"),
      good.replace_all(old="\"0\"", new="\"-1\""),
    ] {
    let rejected = try {
      ignore(@chunktrail.GrowthPolicy::parse(bad))
      false
    } catch {
      @chunktrail.Invalid(_) => true
    }
    assert_true(rejected)
  }
}
