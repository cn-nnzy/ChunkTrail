///|
#derive(ToJson, Eq)
pub struct Route {
  path : Array[String]
  actions : Array[String]
  steps : Array[Step]
}

///|
/// Minimize dynamic imports. Drain the entire static closure of a
/// layer before accepting any candidate from the next layer.
pub fn Build::route(
  self : Build,
  entry : String,
  target : String,
  sizes : Map[String, Int64],
) -> Route raise Problem {
  guard self.nodes.get(entry) is Some(start) && start.entry else {
    raise Invalid("expected entry key '\{entry}'")
  }
  if !self.nodes.contains(target) {
    raise Invalid("unknown target key '\{target}'")
  }
  let mut layer = [(entry, entry, false)]
  let parent : Map[String, String] = Map([])
  let action : Map[String, Bool] = Map([])
  while !layer.is_empty() {
    let later = []
    let mut cursor = 0
    while cursor < layer.length() {
      let (key, from, dynamic) = layer[cursor]
      cursor += 1
      if action.contains(key) {
        continue
      }
      action[key] = dynamic
      if key != entry {
        parent[key] = from
      }
      if key == target {
        let path = chain(parent, target)
        let actions = path.filter(k => k == entry || action[k])
        let steps = self.trace(actions, sizes)
        return { path, actions, steps, }
      }
      let node = self.nodes[key]
      for next in node.imports {
        if !action.contains(next) {
          layer.push((next, key, false))
        }
      }
      for next in node.lazy_keys {
        if !action.contains(next) {
          later.push((next, key, true))
        }
      }
    }
    layer = later
  }
  raise Invalid("'\{target}' unreachable from '\{entry}'")
}
