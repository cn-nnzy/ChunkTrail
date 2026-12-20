///|
#derive(Eq, ToJson)
pub struct FirstUse {
  step : Int32
  bytes : Int64
  via : Array[String]
}

///|
#derive(Eq, ToJson)
pub struct FileChange {
  file : String
  before : FirstUse?
  after : FirstUse?
  delta : Int64
}

///|
fn index_step(
  index : Map[String, FirstUse],
  step : Step,
  number : Int32,
) -> Unit {
  for charge in step.added {
    index[charge.file] = {
      step: number,
      bytes: charge.bytes,
      via: charge.via.copy(),
    }
  }
}

///|
/// Join exact emitted paths, including changes to the first explanation.
/// Steps are one-based. A missing side means no charge during that journey.
pub fn Comparison::file_changes(self : Comparison) -> Array[FileChange] {
  let old : Map[String, FirstUse] = Map([])
  let fresh : Map[String, FirstUse] = Map([])
  for i, change in self.steps {
    index_step(old, change.before, i + 1)
    index_step(fresh, change.after, i + 1)
  }
  let paths = old.keys().collect()
  for file in fresh.keys() {
    if !old.contains(file) {
      paths.push(file)
    }
  }
  // Review paths in UTF-16 lexical order, grouping directory prefixes.
  paths.sort_by(fn(a, b) {
    let left = a.code_units()
    let right = b.code_units()
    for i in 0..<a.length().min(b.length()) {
      if left[i] != right[i] {
        return left[i].compare(right[i])
      }
    }
    a.length().compare(b.length())
  })
  let changes = []
  for file in paths {
    let before = old.get(file)
    let after = fresh.get(file)
    if before == after {
      continue
    }
    let was = match before {
      Some(v) => v.bytes
      None => 0L
    }
    let now = match after {
      Some(v) => v.bytes
      None => 0L
    }
    changes.push(FileChange::{ file, before, after, delta: now - was, })
  }
  changes
}
