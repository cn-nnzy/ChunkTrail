///|
test "budget reports every overage, including a separate total" {
  let policy = @chunktrail.Budget::parse(
    (
      #|{"max_total":"10","steps":[{"target":"home","max_bytes":"2"},{"target":"a","max_bytes":"1"},{"target":"a","max_bytes":"0"}]}
    ),
  )
  let b = demo()
  let sizes = { "h.js": 3L, "a.js": 2L, "c.js": 3L, "c.css": 4L }
  let v = b.evaluate(policy, sizes)
  assert_false(v.passed)
  assert_eq(v.total_excess, 2L)
  assert_eq(v.steps.map(s => s.excess), [1L, 8L, 0L])
  assert_true(
    policy == @chunktrail.Budget::parse(@json.to_json(policy).stringify()),
  )
}

///|
test "total and step boundaries are independent" {
  for
    (cap, step, ok) in [
      ("2", "2", true),
      ("1", "2", false),
      ("2", "1", false),
      ("9223372036854775807", "2", true),
    ] {
    let policy = @chunktrail.Budget::parse(
      (
        $|{"max_total":"\{cap}","steps":[{"target":"home","max_bytes":"\{step}"}]}
      ),
    )
    assert_eq(demo().evaluate(policy, { "h.js": 2L }).passed, ok)
  }
}

///|
test "invalid policy cannot turn into a passing report" {
  for
    bad in [
      "{}", "{\"max_total\":\"0\",\"steps\":[]}", "{\"max_total\":\"0\",\"steps\":[],\"steps\":[]}",
    ] {
    let failed = try {
      ignore(@chunktrail.Budget::parse(bad))
      false
    } catch {
      @chunktrail.Invalid(_) => true
    }
    assert_true(failed)
  }
  for cap in ["-1", "1.1", "1e3", "", "9223372036854775808", " 1"] {
    let failed = try {
      ignore(
        @chunktrail.Budget::parse(
          (
            $|{"max_total":"\{cap}","steps":[{"target":"home","max_bytes":"0"}]}
          ),
        ),
      )
      false
    } catch {
      @chunktrail.Invalid(_) => true
    }
    assert_true(failed)
  }
}
