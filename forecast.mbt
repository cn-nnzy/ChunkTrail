///|
#derive(ToJson, Eq)
pub struct Forecast {
  target : String
  bytes : Int64
  exclusive_bytes : Int64
  shared_bytes : Int64
  files : Array[String]
}

///|
/// Each branch starts with the same loaded chunks and paid files.
/// Sharing is relative to the other immediately available choices only.
pub fn Build::forecast(
  self : Build,
  prefix : Array[String],
  sizes : Map[String, Int64],
) -> Array[Forecast] raise Problem {
  let paid : Map[String, Bool] = Map([])
  let loaded : Map[String, Bool] = Map([])
  let targets = []
  let mut initial = 0L
  if prefix.is_empty() {
    for key, node in self.nodes {
      if node.entry {
        targets.push(key)
      }
    }
  } else {
    let (steps, seen, choices) = self.walk(prefix, sizes)
    for s in steps {
      initial += s.bytes
      for charge in s.added {
        paid[charge.file] = true
      }
    }
    for k in seen.keys() {
      loaded[k] = true
    }
    for k in choices.keys() {
      targets.push(k)
    }
  }
  targets.sort()
  let counts : Map[String, Int32] = Map([])
  let branches : Array[Array[String]] = []
  let mut work = 0
  for target in targets {
    let visited : Map[String, Bool] = Map([])
    let files : Map[String, Bool] = Map([])
    let stack = [target]
    while stack.pop() is Some(k) {
      if loaded.contains(k) || visited.contains(k) {
        continue
      }
      visited[k] = true
      let node = self.nodes[k]
      work += 1 + node.imports.length() + node.css.length()
      if work > 262144 {
        raise Invalid("forecast exceeds 262144 chunk and reference visits")
      }
      for path in [node.file] + node.css {
        if !paid.contains(path) && !files.contains(path) {
          files[path] = true
          counts[path] = counts.get(path).unwrap_or(0) + 1
        }
      }
      for dep in node.imports {
        stack.push(dep)
      }
    }
    let paths = files.keys().collect()
    paths.sort()
    branches.push(paths)
  }
  let result = []
  for i, files in branches {
    let mut bytes = 0L
    let mut shared_bytes = 0L
    for path in files {
      guard sizes.get(path) is Some(n) && n >= 0L else {
        raise Invalid("provide nonnegative byte size for \{path}")
      }
      if n > 9223372036854775807L - initial - bytes {
        raise Invalid("byte count overflow at \{path}")
      }
      bytes += n
      if counts[path] > 1 {
        shared_bytes += n
      }
    }
    result.push(Forecast::{
      target: targets[i],
      bytes,
      exclusive_bytes: bytes - shared_bytes,
      shared_bytes,
      files,
    })
  }
  result
}
