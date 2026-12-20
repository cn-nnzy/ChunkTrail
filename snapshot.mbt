///|
/// Save all modeled paths, including those outside the current journey.
/// Array order is canonical even if the size map was inserted in reverse.
pub fn Build::snapshot(
  self : Build,
  sizes : Map[String, Int64],
) -> String raise Problem {
  let files : Array[Json] = []
  for path in self.paths {
    guard sizes.get(path) is Some(n) && n >= 0L else {
      raise Invalid("snapshot needs nonnegative size for \{path}")
    }
    files.push([@json.to_json(path), @json.to_json(n.to_string())])
  }
  if sizes.length() != files.length() {
    raise Invalid("unexpected size outside manifest")
  }
  let doc : Json = {
    "format": "chunktrail/v1",
    "manifest": @json.to_json(self.source),
    "files": @json.to_json(files),
  }
  let text = doc.stringify()
  if text.length() > 16777216 {
    raise Invalid("snapshot exceeds 16 Mi UTF-16 units")
  }
  text
}

///|
/// Validate the embedded manifest and exact file set without filesystem access.
pub fn Build::restore(
  text : String,
) -> (Build, Map[String, Int64]) raise Problem {
  if text.length() > 16777216 {
    raise Invalid("snapshot exceeds 16 Mi UTF-16 units")
  }
  let doc = @json.parse(text, reject_duplicate_keys=true) catch {
    err => raise Invalid("invalid snapshot JSON: \{err}")
  }
  guard doc is Object(fields) &&
    fields.length() == 3 &&
    fields.get("format") is Some(String("chunktrail/v1")) &&
    fields.get("manifest") is Some(String(source)) &&
    fields.get("files") is Some(Array(rows)) else {
    raise Invalid("expected chunktrail/v1 with manifest and files")
  }
  let build = Build::from_vite(source)
  if rows.length() != build.paths.length() {
    raise Invalid("snapshot file count differs from manifest")
  }
  let sizes : Map[String, Int64] = Map([])
  for i, row in rows {
    guard row is Array([String(path), value]) else {
      raise Invalid("files[\{i}]: expected path and decimal string")
    }
    if sizes.contains(path) {
      raise Invalid("duplicate snapshot file: \{path}")
    }
    sizes[path] = bound(value, "files[\{i}]")
  }
  for path in build.paths {
    if !sizes.contains(path) {
      raise Invalid("missing snapshot file: \{path}")
    }
  }
  (build, sizes)
}
