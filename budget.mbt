///|
#derive(ToJson, Eq)
pub struct Limit {
  target : String
  max_bytes : Int64
}

///|
#derive(ToJson, Eq)
pub struct Budget {
  max_total : Int64
  steps : Array[Limit]
}

///|
#derive(ToJson, Eq)
pub struct Check {
  step : Step
  max_bytes : Int64
  excess : Int64
}

///|
#derive(ToJson, Eq)
pub struct Verdict {
  passed : Bool
  steps : Array[Check]
  total : Int64
  max_total : Int64
  total_excess : Int64
}

///|
/// Decimal strings keep limits exact on JS as well as native.
fn bound(value : Json, field : String) -> Int64 raise Problem {
  guard value is String(s) && !s.is_empty() && s.length() <= 19 else {
    raise Invalid("\{field}: expected unsigned decimal string in Int64 range")
  }
  let mut n = 0L
  for c in s {
    if c < '0' || c > '9' {
      raise Invalid("\{field}: use decimal digits only")
    }
    let digit = (c.to_int() - 48).to_int64()
    if n > (9223372036854775807L - digit) / 10L {
      raise Invalid("\{field}: limit exceeds Int64")
    }
    n = n * 10L + digit
  }
  n
}

///|
pub fn Budget::parse(source : String) -> Budget raise Problem {
  let doc = @json.parse(source, reject_duplicate_keys=true) catch {
    err => raise Invalid("invalid budget JSON: \{err}")
  }
  guard doc is Object(fields) &&
    fields.length() == 2 &&
    fields.get("max_total") is Some(cap) &&
    fields.get("steps") is Some(Array(items)) &&
    !items.is_empty() else {
    raise Invalid("budget needs exactly max_total and a nonempty steps array")
  }
  let max_total = bound(cap, "max_total")
  let steps = []
  for i, item in items {
    guard item is Object(row) &&
      row.length() == 2 &&
      row.get("target") is Some(String(target)) &&
      target != "" &&
      row.get("max_bytes") is Some(limit) else {
      raise Invalid("steps[\{i}]: expected only target and max_bytes")
    }
    steps.push(Limit::{
      target,
      max_bytes: bound(limit, "steps[\{i}].max_bytes"),
    })
  }
  { max_total, steps, }
}

///|
/// Check every occurrence independently. A valid violation is a verdict.
/// Invalid paths and missing data raise Problem before returning a verdict.
pub fn Build::evaluate(
  self : Build,
  budget : Budget,
  sizes : Map[String, Int64],
) -> Verdict raise Problem {
  let trace = self.trace(budget.steps.map(s => s.target), sizes)
  let mut total = 0L
  let mut passed = true
  let steps = []
  for i, step in trace {
    let max_bytes = budget.steps[i].max_bytes
    total += step.bytes
    let excess = if step.bytes > max_bytes {
      passed = false
      step.bytes - max_bytes
    } else {
      0L
    }
    steps.push(Check::{ step, max_bytes, excess, })
  }
  let max_total = budget.max_total
  let total_excess = if total > max_total { total - max_total } else { 0L }
  {
    passed: passed && total_excess == 0L,
    steps,
    total,
    max_total,
    total_excess,
  }
}
