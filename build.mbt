///|
pub(all) suberror Problem {
  Invalid(String)
}

///|
priv struct Chunk {
  file : String
  entry : Bool
  imports : Array[String]
  lazy_keys : Array[String]
  css : Array[String]
}

///|
/// A validated snapshot whose source remains available verbatim.
pub struct Build {
  priv source : String
  priv nodes : Map[String, Chunk]
  priv paths : Array[String]
}

///|
pub fn Build::manifest(self : Build) -> String {
  self.source
}

///|
pub fn Build::files(self : Build) -> Array[String] {
  self.paths.copy()
}

///|
fn check_path(path : String) -> Unit raise Problem {
  if path.contains_any(chars="\\:?#\u0000") {
    raise Invalid("expected a relative output path: \{path}")
  }
  for part in path.split("/") {
    if part == "" || part == "." || part == ".." {
      raise Invalid("unsafe output path: \{path}")
    }
  }
}

///|
fn strings(
  obj : Map[String, Json],
  key : String,
  field : String,
) -> Array[String] raise Problem {
  let values : Array[String] = []
  match obj.get(field) {
    None => ()
    Some(Array(items)) =>
      for item in items {
        guard item is String(s) && s != "" else {
          raise Invalid("\{key}.\{field}: expected nonempty string items")
        }
        values.push(s)
      }
    _ => raise Invalid("\{key}.\{field}: expected array")
  }
  values.sort()
  values
}

///|
pub fn Build::from_vite(source : String) -> Build raise Problem {
  if source.length() > 4194304 {
    raise Invalid("manifest exceeds 4 Mi UTF-16 units")
  }
  let doc = @json.parse(source, reject_duplicate_keys=true) catch {
    err => raise Invalid("invalid manifest JSON: \{err}")
  }
  guard doc is Object(entries) && !entries.is_empty() else {
    raise Invalid("expected a nonempty Vite manifest object")
  }
  let nodes : Map[String, Chunk] = Map([])
  let files : Map[String, Bool] = Map([])
  for key, value in entries {
    guard value is Object(obj) && key != "" else {
      raise Invalid("invalid chunk at key '\{key}'")
    }
    guard obj.get("file") is Some(String(file)) else {
      raise Invalid("\{key}.file: expected string")
    }
    check_path(file)
    let entry = match obj.get("isEntry") {
      None => false
      Some(True) => true
      Some(False) => false
      _ => raise Invalid("\{key}.isEntry: expected boolean")
    }
    let css = strings(obj, key, "css")
    let imports = strings(obj, key, "imports")
    let lazy_keys = strings(obj, key, "dynamicImports")
    if !file.has_suffix(".js") &&
      !file.has_suffix(".mjs") &&
      !file.has_suffix(".css") {
      if entry ||
        !css.is_empty() ||
        !imports.is_empty() ||
        !lazy_keys.is_empty() {
        raise Invalid("\{key}: unsupported executable output \{file}")
      }
      continue
    }
    for path in css {
      check_path(path)
      if !path.has_suffix(".css") {
        raise Invalid("\{key}.css: invalid stylesheet \{path}")
      }
      files[path] = true
    }
    files[file] = true
    nodes[key] = { file, entry, imports, lazy_keys, css, }
  }
  for key, node in nodes {
    for dest in node.imports + node.lazy_keys {
      if !nodes.contains(dest) {
        raise Invalid("\{key}: missing or unsupported dependency '\{dest}'")
      }
    }
  }
  let paths = files.keys().collect()
  paths.sort()
  { source, nodes, paths, }
}
