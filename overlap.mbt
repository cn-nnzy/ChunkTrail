///|
#derive(ToJson, Eq)
pub struct EarlyFile {
  charge : Charge
  needed_by : Array[String]
}

///|
#derive(ToJson, Eq)
pub struct Overlap {
  entry : String
  initial_bytes : Int64
  shared_bytes : Int64
  already_loaded : Array[String]
  files : Array[EarlyFile]
}

///|
/// Intersect each direct choice's transitive static dependencies with
/// cold files. Count each physical output path once across all choices.
pub fn Build::overlap(
  self : Build,
  entry : String,
  sizes : Map[String, Int64],
) -> Overlap raise Problem {
  let (steps, seen, available) = self.walk([entry], sizes)
  let cold = steps[0]
  let targets = available.keys().collect()
  targets.sort()
  let owners : Map[String, Array[String]] = Map([])
  for charge in cold.added {
    owners[charge.file] = []
  }
  let branches = self.closures(targets, Map([]), Map([]))
  for i, paths in branches {
    for path in paths {
      if owners.get(path) is Some(keys) {
        keys.push(targets[i])
      }
    }
  }
  let files = []
  let mut shared_bytes = 0L
  for charge in cold.added {
    let needed_by = owners[charge.file]
    if !needed_by.is_empty() {
      shared_bytes += charge.bytes
      files.push(EarlyFile::{ charge, needed_by, })
    }
  }
  {
    entry,
    initial_bytes: cold.bytes,
    shared_bytes,
    already_loaded: targets.filter(k => seen.contains(k)),
    files,
  }
}
