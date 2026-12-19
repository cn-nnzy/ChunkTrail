///|
#derive(ToJson, Eq)
pub struct Choice {
  target : String
  declared_by : String?
  loaded : Bool
}

///|
/// List cold entries or dynamic targets exposed by a successful trace prefix.
pub fn Build::choices(
  self : Build,
  prefix : Array[String],
  sizes : Map[String, Int64],
) -> Array[Choice] raise Problem {
  if prefix.is_empty() {
    let keys = []
    for key, node in self.nodes {
      if node.entry {
        keys.push(key)
      }
    }
    keys.sort()
    return keys.map(key => Choice::{
      target: key,
      declared_by: None,
      loaded: false,
    })
  }
  let (_, seen, available) = self.walk(prefix, sizes)
  let keys = available.keys().collect()
  keys.sort()
  keys.map(key => Choice::{
    target: key,
    declared_by: available.get(key),
    loaded: seen.contains(key),
  })
}
