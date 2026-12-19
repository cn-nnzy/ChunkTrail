///|
#derive(ToJson, Eq)
pub struct Allowance {
  target : String
  max_growth : Int64
}

///|
#derive(ToJson, Eq)
pub struct GrowthPolicy {
  max_peak_growth : Int64
  max_total_growth : Int64
  steps : Array[Allowance]
}

///|
#derive(ToJson, Eq)
pub struct GrowthCheck {
  change : Change
  max_growth : Int64
  excess : Int64
  prefix_excess : Int64
}

///|
#derive(ToJson, Eq)
pub struct GrowthVerdict {
  passed : Bool
  steps : Array[GrowthCheck]
  peak_growth : Int64
  max_peak_growth : Int64
  total_growth : Int64
  max_total_growth : Int64
  total_excess : Int64
}

///|
pub fn GrowthPolicy::parse(source : String) -> GrowthPolicy raise Problem {
  let doc = @json.parse(source, reject_duplicate_keys=true) catch {
    err => raise Invalid("invalid growth policy JSON: \{err}")
  }
  guard doc is Object(fields) &&
    fields.length() == 3 &&
    fields.get("max_peak_growth") is Some(peak) &&
    fields.get("max_total_growth") is Some(total) &&
    fields.get("steps") is Some(Array(items)) &&
    !items.is_empty() else {
    raise Invalid(
      "expected only max_peak_growth, max_total_growth and nonempty steps",
    )
  }
  let steps = []
  for i, item in items {
    guard item is Object(row) &&
      row.length() == 2 &&
      row.get("target") is Some(String(target)) &&
      target != "" &&
      row.get("max_growth") is Some(limit) else {
      raise Invalid("steps[\{i}]: expected only target and max_growth")
    }
    steps.push(Allowance::{
      target,
      max_growth: bound(limit, "steps[\{i}].max_growth"),
    })
  }
  {
    steps,
    max_peak_growth: bound(peak, "max_peak_growth"),
    max_total_growth: bound(total, "max_total_growth"),
  }
}

///|
/// Only subtract after comparing. A large saving minus a large cap
/// would otherwise underflow the signed range.
fn overage(delta : Int64, allowance : Int64) -> Int64 {
  if delta > allowance {
    delta - allowance
  } else {
    0L
  }
}

///|
/// Replay both sides using policy keys, preserving every failing prefix.
pub fn Build::check_growth(
  self : Build,
  candidate : Build,
  policy : GrowthPolicy,
  baseline_sizes : Map[String, Int64],
  candidate_sizes : Map[String, Int64],
) -> GrowthVerdict raise Problem {
  let comparison = self.compare(
    candidate,
    policy.steps.map(s => s.target),
    baseline_sizes,
    candidate_sizes,
  )
  let total_excess = overage(comparison.delta, policy.max_total_growth)
  let mut passed = total_excess == 0L
  let steps = []
  for i, change in comparison.steps {
    let max_growth = policy.steps[i].max_growth
    let excess = overage(change.delta, max_growth)
    let prefix_excess = overage(change.cumulative_delta, policy.max_peak_growth)
    if excess > 0L || prefix_excess > 0L {
      passed = false
    }
    steps.push(GrowthCheck::{ change, max_growth, excess, prefix_excess, })
  }
  {
    passed,
    steps,
    peak_growth: comparison.peak_extra_bytes,
    max_peak_growth: policy.max_peak_growth,
    total_growth: comparison.delta,
    max_total_growth: policy.max_total_growth,
    total_excess,
  }
}
