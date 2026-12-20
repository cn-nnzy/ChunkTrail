///|
async fn load(root : String) -> (@trail.Build, Map[String, Int64]) {
  if root.has_prefix("snapshot:") {
    let file = root[9:].to_owned()
    let text = try {
      if @fs.file_size(file) > 50331648L {
        raise @trail.Invalid("oversized")
      }
      @utf8.decode(@fs.read_file(file).binary())
    } catch {
      _ =>
        raise @trail.Invalid("check UTF-8 snapshot file (48 MiB max): " + file)
    }
    return @trail.Build::restore(text)
  }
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
  if args.get(1) == Some("--help") || args.get(1) == Some("-h") {
    println(
      (
        #|ChunkTrail   JS and CSS bytes along a Vite journey
        #|
        #|chunktrail BUILD ENTRY [KEY ...]            Trace new files per action
        #|  --choices BUILD [KEY ...]                Discover available targets
        #|  --forecast BUILD [KEY ...]               Price independent next actions
        #|  --route BUILD ENTRY TARGET               Find a minimum dynamic route
        #|  --overlap BUILD ENTRY                    Explain files loaded early
        #|  --snapshot BUILD                         Export a portable baseline
        #|  --compare BASE NEW ENTRY [KEY ...]       Compare two traces
        #|  --files BASE NEW ENTRY [KEY ...]         Show changed file charges
        #|  --html BASE NEW ENTRY [KEY ...]          Print an offline HTML report
        #|  --budget BUILD POLICY.json               Check absolute byte caps
        #|  --growth BASE NEW POLICY.json            Check growth caps
        #|
        #|BUILD, BASE and NEW accept a dist directory or snapshot:FILE.
        #|Exit 0 success, 1 budget exceeded, 2 invalid input or host failure.
      ),
    )
    return
  }
  if args.get(1) == Some("--snapshot") {
    guard args.length() == 3 else {
      raise @trail.Invalid("usage: --snapshot DIST")
    }
    let (build, sizes) = load(args[2])
    @stdio.stdout.write(@utf8.encode(build.snapshot(sizes)))
    return
  }
  if args.get(1) == Some("--growth") {
    guard args.length() == 5 else {
      raise @trail.Invalid("usage: --growth BASE_DIST NEW_DIST POLICY.json")
    }
    let source = @utf8.decode(@fs.read_file(args[4]).binary()) catch {
      _ => raise @trail.Invalid("cannot read UTF-8 growth policy " + args[4])
    }
    let policy = @trail.GrowthPolicy::parse(source)
    let (base, old) = load(args[2])
    let (candidate, fresh) = load(args[3])
    let verdict = base.check_growth(candidate, policy, old, fresh)
    @stdio.stdout.write(@utf8.encode(@json.to_json(verdict).stringify() + "\n"))
    if !verdict.passed {
      @env.exit(1)
    }
    return
  }
  if args.get(1) == Some("--overlap") {
    guard args.length() == 4 else {
      raise @trail.Invalid("usage: --overlap DIST ENTRY")
    }
    let (build, sizes) = load(args[2])
    println(@json.to_json(build.overlap(args[3], sizes)).stringify())
    return
  }
  if args.get(1) == Some("--route") {
    guard args.length() == 5 else {
      raise @trail.Invalid("usage: --route DIST ENTRY TARGET_KEY")
    }
    let (build, sizes) = load(args[2])
    println(@json.to_json(build.route(args[3], args[4], sizes)).stringify())
    return
  }
  if args.get(1) == Some("--forecast") {
    guard args.length() >= 3 else {
      raise @trail.Invalid("usage: --forecast DIST [KEY ...]")
    }
    let (build, sizes) = load(args[2])
    println(
      @json.to_json(build.forecast(args[3:].to_owned(), sizes)).stringify(),
    )
    return
  }
  if args.get(1) == Some("--budget") {
    guard args.length() == 4 else {
      raise @trail.Invalid("usage: --budget DIST POLICY.json")
    }
    let source = @utf8.decode(@fs.read_file(args[3]).binary()) catch {
      _ => raise @trail.Invalid("cannot read UTF-8 budget file " + args[3])
    }
    let policy = @trail.Budget::parse(source)
    let (build, sizes) = load(args[2])
    let verdict = build.evaluate(policy, sizes)
    @stdio.stdout.write(@utf8.encode(@json.to_json(verdict).stringify() + "\n"))
    if !verdict.passed {
      @env.exit(1)
    }
    return
  }
  if args.get(1) == Some("--compare") ||
    args.get(1) == Some("--html") ||
    args.get(1) == Some("--files") {
    guard args.length() >= 5 else {
      raise @trail.Invalid(
        "usage: --compare, --files or --html BASE_DIST NEW_DIST ENTRY [KEY ...]",
      )
    }
    let (base, old) = load(args[2])
    let (candidate, fresh) = load(args[3])
    let comparison = base.compare(candidate, args[4:].to_owned(), old, fresh)
    if args[1] == "--files" {
      println(@json.to_json(comparison.file_changes()).stringify())
    } else if args[1] == "--html" {
      @stdio.stdout.write(@utf8.encode(comparison.html()))
    } else {
      println(@json.to_json(comparison).stringify())
    }
    return
  }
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
