///|
#derive(ToJson, Eq)
pub struct Charge {
  file : String
  bytes : Int64
  via : Array[String]
}

///|
#derive(ToJson, Eq)
pub struct Step {
  target : String
  added : Array[Charge]
  bytes : Int64
}

///| Breadth-first traversal. First discovery gives a shortest static path.

///|
/// Parent pointers avoid copying paths on each graph edge.
fn chain(parent : Map[String, String], key : String) -> Array[String] {
  let path = [key]
  let mut current = key
  while parent.get(current) is Some(prev) {
    current = prev
    path.push(prev)
  }
  path.rev()
}

///| The first key must be an entry. Later keys must be exposed dynamic imports.

///|
/// Each call starts with an empty cache. Sizes are raw bytes by emitted path.
pub fn Build::trace(
  self : Build,
  targets : Array[String],
  sizes : Map[String, Int64],
) -> Array[Step] raise Problem {
  self.walk(targets, sizes).0
}

///|
fn Build::walk(
  self : Build,
  targets : Array[String],
  sizes : Map[String, Int64],
) -> (Array[Step], Map[String, Bool], Map[String, String]) raise Problem {
  if targets.is_empty() {
    raise Invalid("supply an entry key")
  }
  let seen : Map[String, Bool] = Map([])
  let paid : Map[String, Bool] = Map([])
  let available : Map[String, String] = Map([])
  let result = []
  let mut total_paths = 0
  let mut total = 0L
  for i, target in targets {
    guard self.nodes.get(target) is Some(root) else {
      raise Invalid("unknown manifest key '\{target}'")
    }
    if i == 0 && !root.entry {
      raise Invalid("\{target}: first key needs isEntry=true")
    }
    if i > 0 && !available.contains(target) {
      raise Invalid("\{target}: no loaded chunk declares this dynamic import")
    }
    let queue = []
    let parent : Map[String, String] = Map([])
    if !seen.contains(target) {
      seen[target] = true
      queue.push(target)
    }
    let added = []
    let before = total
    let mut pos = 0
    while pos < queue.length() {
      let key = queue[pos]
      pos += 1
      let node = self.nodes[key]
      for file in [node.file] + node.css {
        if paid.contains(file) {
          continue
        }
        guard sizes.get(file) is Some(bytes) && bytes >= 0L else {
          raise Invalid("provide nonnegative byte size for \{file}")
        }
        if bytes > 9223372036854775807L - total {
          raise Invalid("byte count overflow at \{file}")
        }
        let via = chain(parent, key)
        total_paths += via.length()
        if total_paths > 262144 {
          raise Invalid("explanation exceeds 262144 path elements")
        }
        paid[file] = true
        total += bytes
        added.push(Charge::{ file, bytes, via, })
      }
      for next in node.lazy_keys {
        if !available.contains(next) {
          available[next] = key
        }
      }
      for next in node.imports {
        if !seen.contains(next) {
          seen[next] = true
          parent[next] = key
          queue.push(next)
        }
      }
    }
    result.push(Step::{ target, added, bytes: total - before, })
  }
  (result, seen, available)
}
