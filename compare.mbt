///|
#derive(ToJson, Eq)
pub struct Change {
  before : Step
  after : Step
  delta : Int64
  cumulative_delta : Int64
}

///|
#derive(ToJson, Eq)
pub struct Comparison {
  steps : Array[Change]
  before_bytes : Int64
  after_bytes : Int64
  delta : Int64
  peak_extra_bytes : Int64
}

///|
/// Replay identical actions independently. A larger cold start can be hidden by
/// later savings, so record the largest positive cumulative difference as well.
pub fn Build::compare(
  self : Build,
  candidate : Build,
  targets : Array[String],
  baseline_sizes : Map[String, Int64],
  candidate_sizes : Map[String, Int64],
) -> Comparison raise Problem {
  let old = self.trace(targets, baseline_sizes) catch {
    Invalid(message) => raise Invalid("baseline: " + message)
  }
  let fresh = candidate.trace(targets, candidate_sizes) catch {
    Invalid(message) => raise Invalid("candidate: " + message)
  }
  let mut before_bytes = 0L
  let mut after_bytes = 0L
  let mut peak_extra_bytes = 0L
  let steps = []
  for i, before in old {
    let after = fresh[i]
    // Each total fits Int64 by the invariant checked in trace.
    before_bytes += before.bytes
    after_bytes += after.bytes
    let cumulative_delta = after_bytes - before_bytes
    if cumulative_delta > peak_extra_bytes {
      peak_extra_bytes = cumulative_delta
    }
    steps.push(Change::{
      before,
      after,
      delta: after.bytes - before.bytes,
      cumulative_delta,
    })
  }
  {
    steps,
    before_bytes,
    after_bytes,
    delta: after_bytes - before_bytes,
    peak_extra_bytes,
  }
}
