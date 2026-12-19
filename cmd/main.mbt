///|
async fn load(root : String) -> (@trail.Build, Map[String, Int64]) {
  let path = root + "/.vite/manifest.json"
  let source = try {
    if @fs.file_size(path) > 8388608L {
      raise @trail.Invalid("manifest too large")
    }
    @utf8.decode(@fs.read_file(path).binary())
  } catch {
    _ =>
      raise @trail.Invalid(
        "check UTF-8 manifest at \{path} (8 MiB max), build with vite build --manifest",
      )
  }
  let build = @trail.Build::from_vite(source)
  let sizes : Map[String, Int64] = Map([])
  for file in build.files() {
    let size = @fs.file_size(root + "/" + file) catch {
      _ =>
        raise @trail.Invalid(
          "cannot stat \{file} under \{root}, check build output",
        )
    }
    sizes[file] = size
  }
  (build, sizes)
}

///|
async fn run(args : Array[String]) -> Unit {
  if args.get(1) == Some("--choices") && args.length() >= 3 {
    let (build, sizes) = load(args[2])
    println(
      @json.to_json(build.choices(args[3:].to_owned(), sizes)).stringify(),
    )
    return
  }
  guard args.length() >= 3 else {
    raise @trail.Invalid(
      "usage: chunktrail DIST ENTRY [DYNAMIC_KEY ...] or --choices DIST [KEY ...]",
    )
  }
  let (build, sizes) = load(args[1])
  let steps = build.trace(args[2:].to_owned(), sizes)
  println(@json.to_json(steps).stringify())
}

///|
async fn main {
  run(@env.args()) catch {
    @trail.Invalid(message) => {
      @stdio.stderr.write(@utf8.encode(message + "\n"))
      @env.exit(2)
    }
    err => {
      @stdio.stderr.write(@utf8.encode("I/O failure: \{err}\n"))
      @env.exit(2)
    }
  }
}
