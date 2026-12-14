///|
/// The command layer of a memory, from a shell.
///
/// The library is `riantr/tesseract/src/tesseract_memory`; this is the window
/// onto it, shared by the binaries that run it. Every argument is one command,
/// and they run in order against one shared memory — the same shape `cmd/main`
/// uses for its statements, because a memory is only interesting as a
/// *sequence* of things done to it.
///
/// The layer holds no store of its own: it is given one, it works on it, and
/// it says what happened. That is what lets two binaries share it — one keeps
/// its memory in the process, the other writes it to a file — without either
/// of them knowing about the other.
///
/// Everything the commands report goes to stdout; the failures go to stderr.
/// There is no export here writing a document, so the split is only to keep a
/// failure out of a pipeline that reads stdout.
pub struct Options {
  capacity : Int32
  max_bytes : Int64
  default_ttl : @tesseract_memory.Ttl
  eviction : @tesseract_memory.EvictionPolicy
  similarity : @tesseract_memory.Similarity
  recency : @tesseract_memory.Recency
  manual : Bool
  scope_name : String
  file : String?
}

///|
/// The options a memory starts with.
///
/// The defaults are the ones the memory tier has: a hundred entries, no byte
/// budget, no expiry, LRU eviction, Jaccard similarity, and no recency
/// weighting.
pub fn default_options() -> Options {
  {
    capacity: 100,
    max_bytes: 0L,
    default_ttl: @tesseract_memory.ttl_never(),
    eviction: @tesseract_memory.evict_lru(),
    similarity: @tesseract_memory.similarity_jaccard(),
    recency: @tesseract_memory.recency_none(),
    manual: false,
    scope_name: @tesseract_memory.default_scope_name(),
    file: None,
  }
}

///|
/// The configuration these options describe.
pub fn Options::config(self : Options) -> @tesseract_memory.Config {
  @tesseract_memory.default_config()
  .with_capacity(self.capacity)
  .with_max_bytes(self.max_bytes)
  .with_default_ttl(self.default_ttl)
  .with_eviction(self.eviction)
  .with_similarity(self.similarity)
  .with_recency(self.recency)
}

///|
/// What is wrong with these options, or `None` when there is nothing wrong.
///
/// A capacity of zero or less cannot be honoured, and a negative byte budget
/// would read as the one value that means no limit at all. The library
/// replaces a setting it cannot use, but a person who typed a flag deserves
/// to be told, not to be given a different memory than they asked for.
pub fn Options::problem(self : Options) -> String? {
  if self.capacity <= 0 {
    return Some("the capacity must be a positive number of entries")
  }
  if self.max_bytes < 0L {
    return Some("the byte budget cannot be negative (0 means no budget)")
  }
  None
}

///|
/// Whether these options can be honoured, saying why when they cannot.
///
/// The two memory binaries ask the same question and used to answer it in the
/// same words, written out twice. A person who typed a bad flag should be told
/// the same thing whichever binary they typed it into, so the question and the
/// answer live here.
pub fn options_are_usable(options : Options) -> Bool {
  match options.problem() {
    Some(message) => {
      warn(message)
      false
    }
    None => true
  }
}

///|
/// How the binary that opened this layer is run.
///
/// The help says how to run the binary, and the binaries are run differently:
/// one is a plain command, the other needs a target and a file. The layer
/// holds this so the help can say the truth about whichever binary asked for
/// it, and so the two binaries do not have to keep two copies of the same
/// text in step with each other.
///
/// The extra lines are the binary's own: the options and the commands it has
/// and the layer does not. The layer cannot know them — it is shared by
/// binaries that do not have the same ones — so the binary says them.
pub struct Usage {
  usage : String
  extra_options : Array[String]
  extra_commands : Array[String]
}

///|
/// How this binary is run, for the help.
pub fn usage(
  usage_line : String,
  extra_options : Array[String],
  extra_commands : Array[String],
) -> Usage {
  { usage: usage_line, extra_options, extra_commands, }
}

///|
/// The options and the commands, from the arguments.
///
/// The options come first and configure the store; everything after them is a
/// command. An option that is missing its value is not an option: it is
/// treated as a command, and a command that is not one is reported.
pub fn parse_session(argv : ArrayView[String]) -> (Options, Array[String]) {
  // The defaults come from `default_options`, so the options a session starts
  // with are the ones the function says it has.
  //
  // They used to be written out a second time here, and that was not a
  // duplication of convenience: the two statements were independent, so a
  // change to one of them left the other saying something else. The defaults
  // the CLI actually used were the ones written *here*, and the ones a caller
  // read from `default_options` were the ones written there.
  let defaults = default_options()
  let mut capacity = defaults.capacity
  let mut max_bytes = defaults.max_bytes
  let mut default_ttl = defaults.default_ttl
  let mut eviction = defaults.eviction
  let mut similarity = defaults.similarity
  let mut recency = defaults.recency
  let mut manual = defaults.manual
  let mut scope_name = defaults.scope_name
  let mut file : String? = defaults.file
  let commands : Array[String] = []
  let mut i = 0
  while i < argv.length() {
    let a = argv[i]
    if a == "--capacity" && i + 1 < argv.length() {
      capacity = @tesseract.parse_int(argv[i + 1]).unwrap_or(defaults.capacity)
      i = i + 2
      continue
    }
    if a == "--max-bytes" && i + 1 < argv.length() {
      max_bytes = match @tesseract.parse_int(argv[i + 1]) {
        Some(v) => v.to_int64()
        None => defaults.max_bytes
      }
      i = i + 2
      continue
    }
    if a == "--ttl" && i + 1 < argv.length() {
      default_ttl = ttl_of(
        @tesseract.parse_int(argv[i + 1]).unwrap_or(0).to_int64(),
      )
      i = i + 2
      continue
    }
    if a == "--evict" && i + 1 < argv.length() {
      eviction = eviction_of(argv[i + 1])
      i = i + 2
      continue
    }
    if a == "--by" && i + 1 < argv.length() {
      similarity = similarity_of(argv[i + 1])
      i = i + 2
      continue
    }
    if a == "--half-life" && i + 1 < argv.length() {
      let ms = @tesseract.parse_int(argv[i + 1]).unwrap_or(0).to_int64()
      if ms > 0L {
        recency = @tesseract_memory.recency_decay(ms)
      }
      i = i + 2
      continue
    }
    if a == "--manual-clock" {
      manual = true
      i = i + 1
      continue
    }
    if a == "--scope" && i + 1 < argv.length() {
      scope_name = argv[i + 1]
      i = i + 2
      continue
    }
    if a == "--file" && i + 1 < argv.length() {
      file = Some(argv[i + 1])
      i = i + 2
      continue
    }
    commands.push(a)
    i = i + 1
  }
  (
    {
      capacity,
      max_bytes,
      default_ttl,
      eviction,
      similarity,
      recency,
      manual,
      scope_name,
      file,
    },
    commands,
  )
}

///|
/// Everything the commands report goes to stdout.
pub fn out(text : String) -> Unit {
  println(text)
}

///|
/// Always-diagnostic output.
pub fn warn(text : String) -> Unit {
  eprintln(text)
}

///|
/// Split a command into its words, on runs of whitespace.

///|
/// The words of a command, with double quotes grouping several of them.
///
/// A key is any text the store will take, and a **markdown document written by
/// hand naturally carries keys with spaces in them** — `### where the build
/// lives` is a heading somebody typed. Without quoting, a command could neither
/// create nor address such a key: `put` takes the first word as the key, and
/// `get` used to take the first word and *drop the rest without saying so*.
///
/// So a double-quoted run is one word, and the spaces inside it are part of it.
/// The quotes themselves are not part of it, and a `\"` inside a quoted run is
/// a literal quote.
///
/// The rules are narrow on purpose, because the wide ones break what worked:
///
///   - a quote opens a run **only at the start of a word** — a quote in the
///     middle of a word is an ordinary character, so a JSON value
///     (`{"name":"ada"}`) reaches the store exactly as it was typed;
///   - a quote opens a run **only if the run is closed** — a quote with no
///     partner is an ordinary character too, so nothing is swallowed and no
///     value turns into nothing without saying so;
///   - text outside quotes splits on whitespace as it always did, which means
///     every command that worked before still works: quoting only ever makes
///     a word *longer*.
///
/// The words are walked by character and not by code unit, so a character
/// outside the basic plane — an emoji — stays one character instead of
/// becoming two question marks.
fn split_ws(text : String) -> Array[String] {
  let out : Array[String] = []
  let mut i = 0
  while i < text.length() {
    let (ch, next) = @tesseract.char_at(text, i)
    if @tesseract.is_space(ch.to_int()) {
      i = next
      continue
    }
    let b = StringBuilder::StringBuilder()
    let mut at = i
    while at < text.length() {
      let (c, after) = @tesseract.char_at(text, at)
      if @tesseract.is_space(c.to_int()) {
        break
      }
      if c == '"' && at == i {
        // A quote that is never closed is a quote character and not the start
        // of a run: a command that says `put k "` meant a quote, and taking
        // the rest of the line for a run that never ends would throw it away.
        match closing_quote(text, after) {
          Some(close) => {
            write_quoted(b, text, after, close)
            at = close + 1
            continue
          }
          None => ()
        }
      }
      b.write_char(c)
      at = after
    }
    out.push(b.to_string())
    i = at
  }
  out
}

///|
/// The index of the quote that closes a run, or `None` when there is none.
///
/// A backslash before a quote hides it; a backslash before anything else is a
/// backslash and the scan carries on past it.
fn closing_quote(text : String, from : Int32) -> Int32? {
  let mut i = from
  while i < text.length() {
    let (ch, next) = @tesseract.char_at(text, i)
    if ch == '\\' {
      if next < text.length() {
        let (after, after_next) = @tesseract.char_at(text, next)
        if after == '"' {
          i = after_next
          continue
        }
      }
      i = next
      continue
    }
    if ch == '"' {
      return Some(i)
    }
    i = next
  }
  None
}

///|
/// Copies a quoted run into the word being built.
///
/// The run is the text between the two quotes. A `\"` inside it is a literal
/// quote and a backslash before anything else is a backslash.
fn write_quoted(
  b : StringBuilder,
  text : String,
  from : Int32,
  to : Int32,
) -> Unit {
  let mut i = from
  while i < to {
    let (ch, next) = @tesseract.char_at(text, i)
    if ch == '\\' && next < to {
      let (after, after_next) = @tesseract.char_at(text, next)
      if after == '"' {
        b.write_char('"')
        i = after_next
        continue
      }
    }
    b.write_char(ch)
    i = next
  }
}

///|
/// The place of the first `=` in the text, or -1.
///
/// The labels and the filters are written `key=value`, and a value may itself
/// contain an `=`, so the split is at the **first** one.
fn index_of_equal(text : String) -> Int32 {
  let n = text.length()
  let mut i = 0
  while i < n {
    if text.at(i).to_int() == 61 {
      return i
    }
    i = i + 1
  }
  -1
}

///|
/// A `key=value` argument, split at the first `=`.
///
/// `None` when there is no `=` at all: `kind` on its own is a label the entry
/// must *have*, and the caller has to say which they meant.
fn key_and_value(text : String) -> (String, String)? {
  let at = index_of_equal(text)
  if at < 0 {
    None
  } else {
    Some(
      (
        @tesseract.slice(text, 0, at),
        @tesseract.slice(text, at + 1, text.length()),
      ),
    )
  }
}

///|
/// The eviction policy a name stands for.
fn eviction_of(name : String) -> @tesseract_memory.EvictionPolicy {
  if name == "lfu" {
    @tesseract_memory.evict_lfu()
  } else if name == "expiry" {
    @tesseract_memory.evict_soonest_expiry()
  } else if name == "oldest" {
    @tesseract_memory.evict_oldest()
  } else if name == "largest" {
    @tesseract_memory.evict_largest()
  } else {
    @tesseract_memory.evict_lru()
  }
}

///|
/// The similarity a name stands for.
fn similarity_of(name : String) -> @tesseract_memory.Similarity {
  if name == "cosine" {
    @tesseract_memory.similarity_cosine()
  } else if name == "containment" {
    @tesseract_memory.similarity_containment()
  } else if name == "structure" {
    @tesseract_memory.similarity_structure()
  } else {
    @tesseract_memory.similarity_jaccard()
  }
}

///|
/// A TTL from a number of milliseconds.
fn ttl_of(ms : Int64) -> @tesseract_memory.Ttl {
  @tesseract_memory.ttl_absolute(ms)
}

///|
/// The help: how the binary is run, the options and the commands.
///
/// The usage line and the options that are not shared belong to the binary
/// that asked for the help, so the help describes the binary rather than the
/// layer.
pub fn print_help(u : Usage) -> Unit {
  out("")
  out("usage: " + u.usage)
  out("")
  out("options:")
  out(
    "  --capacity N              how many entries the memory holds (default 100)",
  )
  out(
    "  --max-bytes N             a budget for the stored values, in UTF-8 bytes (0: none)",
  )
  out(
    "  --ttl MS                  the default lifetime of a put (default: never)",
  )
  out(
    "  --evict NAME              lru | lfu | expiry | oldest | largest   (default lru)",
  )
  out("  --by NAME                 jaccard | cosine | containment | structure")
  out(
    "  --half-life MS            halve an entry's weight every MS (0: no decay)",
  )
  out("  --manual-clock            a clock that only the advance command moves")
  out(
    "  --scope NAME              the scope the commands work in (default: default)",
  )
  for line in u.extra_options {
    out(line)
  }
  out("")
  out("commands:")
  out("  put <key> <value...>      remember a value")
  out("  put <key> <value...> --ttl MS --sliding")
  out("  put <key> <value...> --importance N   how much it counts, in (0, 1]")
  out(
    "  put <key> <value...> --meta k=v        label it, as many times as you like",
  )
  out("  put <key> <value...> --pinned         never evict it to make room")
  out("  get <key>                 read a value")
  out("  versions <key>            what this key said before")
  out("  del <key>                 forget a key")
  out("  touch <key>               refresh a key without reading it")
  out("  pin <key>                 never evict this key to make room")
  out("  unpin <key>               let it be evicted again")
  out("  keys                      the live keys")
  out("  entries                   the live entries, with their ages")
  out("  entries --where k=v       only the entries with that label")
  out("  search <query...> [-k N] the entries most like the query")
  out("  search <query...> --where k=v   only the entries with that label")
  out("  search-all <query...>     the same, over every scope")
  out("  scopes                    the scopes that hold something")
  out(
    "  kinds                     the kinds this scope holds, and how many of each",
  )
  out("  scope <name>              work in another scope from here on")
  out(
    "  branch                   the branch the commands work in, and where it came from",
  )
  out("  branch <name>            work in another branch from here on")
  out(
    "  branches                 the branches, and the line each was forked from",
  )
  out(
    "  fork <name>              fork this branch into a new one, and work in it",
  )
  out("  sweep                     drop what has expired")
  out("  stats                     what the memory has done")
  out("  advance <ms>              move a manual clock forward")
  out("  clear                     forget everything in this scope")
  out("  clear-all                 forget everything in every scope")
  out("  demo                      a short tour")
  for line in u.extra_commands {
    out(line)
  }
  out("")
  out("a key with spaces in it is written in quotes, and the quotes are not")
  out("part of it: get \"where the build lives\"")
  out("")
  out("filters:")
  out("  --where k=v               the entry has the label k with the value v")
  out("  --where k                 the entry has the label k, with any value")
  out("  --without k               the entry does not have the label k")
  out(
    "  --without k=v             the entry does not have the label k with the value v",
  )
  out("  --kind K                  the entry is of the kind K")
  out("")
}

///|
/// Whether this command is about the branches.
///
/// A binary whose memory lives in a **file** refuses the branch commands: the
/// file carries one environment, and a branch that was written into it would
/// come back as a plain set of entries with the edge to its parent lost. So
/// the layer says which commands those are, and the binary that cannot keep
/// them says so before the work is done rather than after it is lost.
pub fn is_branch(text : String) -> Bool {
  let words = split_ws(text)
  if words.length() == 0 {
    return false
  }
  words[0] == "fork" || words[0] == "branch" || words[0] == "branches"
}

///|
/// The words of a command.
///
/// The layer splits a command into its words itself, and a binary that has a
/// command of its own needs the same split — so the split is public. A binary
/// that adds a command does not have to guess where the words begin and end,
/// and it cannot get it wrong in a way the layer would not.
pub fn words_of(text : String) -> Array[String] {
  split_ws(text)
}

///|
/// One command.
///
/// Returns the scope the **next** command works in: the `scope` command
/// changes it, and every other command leaves it alone.
pub fn run_command(
  m : @tesseract_memory.Memory,
  scope : @tesseract_memory.Scope,
  text : String,
  u : Usage,
) -> @tesseract_memory.Scope {
  let words = split_ws(text)
  if words.length() == 0 {
    return scope
  }
  let verb = words[0]
  if verb == "scope" {
    if words.length() < 2 {
      out(scope.name())
      return scope
    }
    if words.length() > 2 {
      warn(
        "scope takes one name, and this is " +
        (words.length() - 1).to_string() +
        ". A scope with spaces goes in quotes: scope \"my scope\"",
      )
      return scope
    }
    let next = m.scope(words[1])
    out("scope -> " + next.name())
    return next
  }
  command(m, scope, words, u)
  scope
}

///|
/// The one key a command takes, or `None` when it was not given exactly one.
///
/// Every command that names a key names **one**: a key with spaces in it is
/// written in quotes, and `split_ws` has already made that one word. So anything
/// past the first word is a mistake, and the mistake used to be invisible —
/// `get where the build lives` looked up `where` and said nothing about the
/// three words it had thrown away.
///
/// Refusing is the honest answer: the caller learns that the key has spaces and
/// how to say so, and no command ever acts on half of what it was given.
fn key_of(words : Array[String], verb : String) -> String? {
  if words.length() < 2 {
    warn(verb + " needs a key")
    return None
  }
  if words.length() > 2 {
    if words[1].has_prefix("\"") && !words[1].has_suffix("\"") {
      // The key was quoted and the quote was never closed, so what follows are
      // the rest of a key the reader meant to write down. Saying "a key with
      // spaces goes in quotes" to somebody who did quote it would be advice
      // they had already taken.
      warn(
        verb +
        " has a quote that is not closed. A key with spaces goes in quotes: " +
        verb +
        " \"two words\"",
      )
      return None
    }
    warn(
      verb +
      " takes one key, and this is " +
      (words.length() - 1).to_string() +
      ". A key with spaces goes in quotes: " +
      verb +
      " \"two words\"",
    )
    return None
  }
  Some(words[1])
}

///|
/// One action, against one scope.
fn command(
  m : @tesseract_memory.Memory,
  scope : @tesseract_memory.Scope,
  words : Array[String],
  u : Usage,
) -> Unit {
  let verb = words[0]
  if verb == "help" || verb == "--help" || verb == "-h" {
    print_help(u)
    return
  }
  if verb == "demo" {
    demo(m)
    return
  }
  if verb == "put" {
    put(scope, words)
    return
  }
  if verb == "get" {
    let key = match key_of(words, "get") {
      None => return
      Some(k) => k
    }
    let value = scope.get(key)
    match value {
      None => out(key + " -> (nothing)")
      Some(v) => out(key + " -> " + v)
    }
    return
  }
  if verb == "versions" {
    let key = match key_of(words, "versions") {
      None => return
      Some(k) => k
    }
    // The entry is read rather than fetched: asking what a key said before is
    // not a use of it, and a report should not change what it reports.
    match scope.entry(key) {
      None => out(key + " -> (nothing)")
      Some(entry) => {
        out(key + " -> " + entry.value())
        for version in entry.versions() {
          out(key + " was -> " + version)
        }
      }
    }
    return
  }
  if verb == "del" || verb == "delete" {
    let key = match key_of(words, verb) {
      None => return
      Some(k) => k
    }
    if scope.delete(key) {
      out("forgot " + key)
    } else {
      out(key + " -> (nothing to forget)")
    }
    return
  }
  if verb == "touch" {
    let key = match key_of(words, "touch") {
      None => return
      Some(k) => k
    }
    if scope.touch(key) {
      out("refreshed " + key)
    } else {
      out(key + " -> (nothing to refresh)")
    }
    return
  }
  if verb == "pin" || verb == "unpin" {
    let key = match key_of(words, verb) {
      None => return
      Some(k) => k
    }
    let done = if verb == "pin" { scope.pin(key) } else { scope.unpin(key) }
    if done {
      if verb == "pin" {
        out("pinned " + key)
      } else {
        out("unpinned " + key)
      }
    } else {
      out(key + " -> (nothing to " + verb + ")")
    }
    return
  }
  if verb == "keys" {
    out(scope.keys().join(", "))
    return
  }
  if verb == "entries" {
    entries(m, scope, words)
    return
  }
  if verb == "search" {
    search(scope, words)
    return
  }
  if verb == "search-all" {
    search_all(m, words)
    return
  }
  if verb == "scopes" {
    let names = m.scopes()
    if names.length() == 0 {
      out("(no scopes hold anything)")
      return
    }
    out(names.join(", "))
    return
  }
  if verb == "fork" {
    fork_branch(m, words)
    return
  }
  if verb == "branch" {
    branch_of(m, words)
    return
  }
  if verb == "branches" {
    branches_of(m)
    return
  }
  if verb == "kinds" {
    let kinds = scope.kinds()
    if kinds.length() == 0 {
      out("(no kinds hold anything)")
      return
    }
    for (kind, count) in kinds {
      out("  " + kind + " " + count.to_string())
    }
    return
  }
  if verb == "sweep" {
    let gone = m.sweep()
    out("dropped " + gone.to_string() + " expired")
    return
  }
  if verb == "advance" {
    if words.length() < 2 {
      warn("advance needs a number of milliseconds")
      return
    }
    let ms = @tesseract.parse_int(words[1]).unwrap_or(0).to_int64()
    if m.advance(ms) {
      out("clock -> " + m.now().to_string() + "ms")
    } else {
      warn("the clock is the host's; it does not move on request")
    }
    return
  }
  if verb == "clear" {
    scope.clear()
    out("forgotten everything in " + scope.name())
    return
  }
  if verb == "clear-all" {
    m.clear()
    out("forgotten everything, in every scope")
    return
  }
  if verb == "stats" {
    let s = m.stats()
    out("scope     " + scope.name())
    out("size      " + scope.size().to_string())
    out("total     " + m.size().to_string() + " of " + m.capacity().to_string())
    out(bytes_line(m, ""))
    out("puts      " + s.puts.to_string())
    out("updates   " + s.updates.to_string())
    out("gets      " + s.gets.to_string())
    out("hits      " + s.hits.to_string())
    out("misses    " + s.misses.to_string())
    out("deletes   " + s.deletes.to_string())
    out("evictions " + s.evictions.to_string())
    out("expired   " + s.expirations.to_string())
    return
  }
  warn("unknown command: " + verb + " (try help)")
}

///|
/// `put <key> <value...> [--ttl MS] [--sliding] [--importance N] [--meta k=v]
/// [--pinned]`
///
/// The value is the rest of the line with the flags taken out, so
/// `put greeting hello world --ttl 1000` stores `hello world`.
///
/// The **importance** is how much the entry counts in a search, in `(0, 1]`.
/// One is the default and the most an entry can count; a lower number counts
/// less, so the entry is found less strongly. The store refuses an
/// importance outside that range, and so does the shell — a person who typed a
/// flag deserves to be told, not to be given a different memory than they
/// asked for.
///
/// The **labels** are written `--meta key=value`, and there may be several:
/// they are what a filtered search looks at. A label with no name is refused,
/// because a label with no name is not a label.
///
/// The **pin** says the entry is never thrown away to make room for another
/// one. It does not make the entry immortal: a pinned entry with a lifetime
/// still dies when its time is up.
fn put(scope : @tesseract_memory.Scope, words : Array[String]) -> Unit {
  if words.length() < 2 {
    warn("put needs a key and a value")
    return
  }
  let key = words[1]
  let mut sliding = false
  let mut pinned = false
  let mut kind : String? = None
  let mut explicit_ms : Int64? = None
  let mut importance : Double? = None
  let meta_pairs : Array[(String, String)] = []
  let value_parts : Array[String] = []
  let mut i = 2
  while i < words.length() {
    if words[i] == "--sliding" {
      sliding = true
    } else if words[i] == "--pinned" {
      pinned = true
    } else if words[i] == "--kind" && i + 1 < words.length() {
      kind = Some(words[i + 1])
      i = i + 1
    } else if words[i] == "--ttl" && i + 1 < words.length() {
      explicit_ms = Some(
        @tesseract.parse_int(words[i + 1]).unwrap_or(0).to_int64(),
      )
      i = i + 1
    } else if words[i] == "--importance" && i + 1 < words.length() {
      match @tesseract.parse_float(words[i + 1]) {
        Some(value) => importance = Some(value)
        None => {
          warn("the importance is not a number: " + words[i + 1])
          return
        }
      }
      i = i + 1
    } else if words[i] == "--meta" && i + 1 < words.length() {
      match key_and_value(words[i + 1]) {
        Some(pair) => {
          if pair.0.is_empty() {
            warn("the label needs a name: " + words[i + 1])
            return
          }
          meta_pairs.push(pair)
        }
        None => {
          warn("the label must be key=value: " + words[i + 1])
          return
        }
      }
      i = i + 1
    } else {
      value_parts.push(words[i])
    }
    i = i + 1
  }
  let configured = scope.default_ttl()
  let ttl = match explicit_ms {
    Some(ms) =>
      if sliding {
        @tesseract_memory.ttl_sliding(ms)
      } else {
        @tesseract_memory.ttl_absolute(ms)
      }
    None =>
      if sliding {
        match configured {
          @tesseract_memory.Ttl::Never => @tesseract_memory.ttl_never()
          @tesseract_memory.Ttl::Absolute(ms) =>
            @tesseract_memory.ttl_sliding(ms)
          @tesseract_memory.Ttl::Sliding(ms) =>
            @tesseract_memory.ttl_sliding(ms)
        }
      } else {
        configured
      }
  }
  // A lifetime of nothing, or one in the past, is an entry that is dead on
  // arrival: the store refuses it, and so does the shell.
  if !ttl.is_valid() {
    warn("the lifetime must be at least one millisecond")
    return
  }
  let mut spec = @tesseract_memory.default_spec().with_ttl(ttl)
  match importance {
    None => ()
    Some(value) => {
      if value <= 0.0 || value > 1.0 {
        warn("the importance must be more than zero and at most one")
        return
      }
      spec = spec.with_importance(value)
    }
  }
  // The kind is the `kind` label, so it cannot be two things at once: a kind
  // given as `--kind` and a kind given as a label have to agree, and a person
  // who typed both deserves to be told rather than given one of them.
  let pairs = meta_pairs.copy()
  match kind {
    Some(k) => {
      if k.is_empty() {
        warn("the kind needs a name")
        return
      }
      for pair in pairs {
        if pair.0 == @tesseract_memory.KIND_LABEL && pair.1 != k {
          warn(
            "the kind is given twice, and differently: " + pair.1 + " and " + k,
          )
          return
        }
      }
      pairs.push((@tesseract_memory.KIND_LABEL, k))
    }
    None => ()
  }
  if pairs.length() > 0 {
    spec = spec.with_metadata(@tesseract_memory.new_metadata(pairs))
  }
  if pinned {
    spec = spec.with_pinned(true)
  }
  let value = value_parts.join(" ")
  if scope.put_spec(key, value, spec) {
    out(key + " -> " + value)
  } else {
    warn("could not store " + key)
  }
}

///|
/// `fork <name>` — fork the environment the memory is in into a new branch.
///
/// The branch starts with everything the memory held at this moment, and the
/// commands that follow work in it. The branch it was forked from keeps its
/// own entries: the two lines are separate from here on.
///
/// A name that is taken is refused, and so is the root's own name — a second
/// line under the root's name would be two lines with one name.
fn fork_branch(m : @tesseract_memory.Memory, words : Array[String]) -> Unit {
  if words.length() < 2 {
    warn("fork needs a name")
    return
  }
  if words.length() > 2 {
    warn(
      "fork takes one name, and this is " +
      (words.length() - 1).to_string() +
      ". A name with spaces goes in quotes: fork \"two words\"",
    )
    return
  }
  let name = words[1]
  let parent = m.current_branch()
  if !m.fork(name) {
    warn(
      "could not fork " +
      name +
      ": the name is taken, or it is the root's own name",
    )
    return
  }
  if !m.switch_branch(name) {
    warn("could not work in " + name)
    return
  }
  out("branch -> " + name + " (forked from " + parent + ")")
}

///|
/// `branch [<name>]` — work in another branch, or say which one this is.
///
/// With no name it says where the memory is and how it got there: the chain
/// of branches it was forked from, the root first. With a name it works in
/// that branch, and the commands that follow write into it.
fn branch_of(m : @tesseract_memory.Memory, words : Array[String]) -> Unit {
  if words.length() == 1 {
    let current = m.current_branch()
    if current == @tesseract_memory.main_branch_name() {
      out("branch -> " + current + " (the root)")
      return
    }
    out("branch -> " + current + " (" + m.ancestors(current).join(" <- ") + ")")
    return
  }
  if words.length() > 2 {
    warn(
      "branch takes one name, and this is " +
      (words.length() - 1).to_string() +
      ". A name with spaces goes in quotes: branch \"two words\"",
    )
    return
  }
  let name = words[1]
  if !m.switch_branch(name) {
    warn("there is no branch called " + name)
    return
  }
  out("branch -> " + name)
}

///|
/// `branches` — the branches, and the line each of them was forked from.
///
/// The root is one of them: it is the line the others were forked from, and a
/// caller asking what branches exist wants the whole tree.
fn branches_of(m : @tesseract_memory.Memory) -> Unit {
  let names = m.branches()
  if names.length() == 0 {
    out("(no branches)")
    return
  }
  for name in names {
    let branch = match m.branch(name) {
      None => continue
      Some(b) => b
    }
    let parent = match branch.parent() {
      None => "(the root)"
      Some(p) => p
    }
    out("  " + branch.name() + "  from " + parent)
  }
}

///|
/// `search <query...> [-k N] [--where k=v] [--where k] [--without k]`
///
/// The query is the rest of the line, so `search red apple` looks for those
/// two words together rather than for the word "red".
///
/// The **filters** say what the entries have to be labelled. `--where k=v`
/// asks for the label `k` with the value `v`, `--where k` asks for the label
/// `k` with any value, and `--without k` asks for the label `k` to be absent.
/// Several of them are combined with *and*: every one of them has to hold.
///
/// The filter chooses the **candidates**, so an entry the filter turns away
/// is not looked at at all — even when it is a better match than the ones that
/// are left.
fn search(scope : @tesseract_memory.Scope, words : Array[String]) -> Unit {
  if words.length() < 2 {
    warn("search needs a query")
    return
  }
  let (query, k, filter) = query_filter_and_k(words)
  let hits = match filter {
    Some(f) => scope.search_filtered(query, k, f)
    None => scope.search(query, k)
  }
  if hits.length() == 0 {
    out("(nothing like that)")
    return
  }
  for hit in hits {
    out(
      hit.key() +
      "  " +
      format_score(hit.score()) +
      "  " +
      hit.value() +
      labels_of(hit),
    )
  }
}

///|
/// `search-all <query...> [-k N] [--where ...] [--without ...]`
///
/// The same search over every scope, so each hit says which scope it is in —
/// a key is unique only within a scope, and without the scope the answer
/// cannot say which entry it found.
fn search_all(m : @tesseract_memory.Memory, words : Array[String]) -> Unit {
  if words.length() < 2 {
    warn("search-all needs a query")
    return
  }
  let (query, k, filter) = query_filter_and_k(words)
  let hits = match filter {
    Some(f) => m.search_all_filtered(query, k, f)
    None => m.search_all(query, k)
  }
  if hits.length() == 0 {
    out("(nothing like that)")
    return
  }
  for hit in hits {
    out(
      hit.scope() +
      "  " +
      hit.key() +
      "  " +
      format_score(hit.score()) +
      "  " +
      hit.value() +
      labels_of(hit),
    )
  }
}

///|
/// `entries [--where k=v] [--where k] [--without k]`
///
/// The entries of this scope, in key order. With a filter, only the ones
/// whose labels satisfy it — so this is retrieval **by** the labels rather than
/// by the words.
fn entries(
  m : @tesseract_memory.Memory,
  scope : @tesseract_memory.Scope,
  words : Array[String],
) -> Unit {
  let (_, _, filter) = query_filter_and_k(words)
  let list = match filter {
    Some(f) => scope.entries_filtered(f)
    None => scope.entries()
  }
  let now = m.now()
  for entry in list {
    out("  " + entry.describe(now))
  }
}

///|
/// The labels of a hit, for the end of the line.
///
/// A hit with no labels says nothing extra: the line would end in a space.
fn labels_of(hit : @tesseract_memory.Hit) -> String {
  if hit.metadata().is_empty() {
    ""
  } else {
    "  " + hit.metadata().describe()
  }
}

///|
/// The filter a `--where` argument stands for.
///
/// `k=v` asks for the label `k` with the value `v`; a bare `k` asks for the
/// label `k` with any value.
fn condition_of(text : String) -> @tesseract_memory.MetadataFilter {
  match key_and_value(text) {
    Some(pair) => @tesseract_memory.filter_equals(pair.0, pair.1)
    None => @tesseract_memory.filter_has(text)
  }
}

///|
/// The filter a `--without` argument stands for.
///
/// `k=v` asks for the label `k` **not** to carry the value `v`; a bare `k`
/// asks for the label `k` to be absent. It is the mirror of `--where`, and it
/// splits the same way — a `--without` that did not would ask for the absence
/// of a label called "kind=task", which is a label nobody wrote.
fn exclusion_of(text : String) -> @tesseract_memory.MetadataFilter {
  match key_and_value(text) {
    Some(pair) => @tesseract_memory.filter_not_equals(pair.0, pair.1)
    None => @tesseract_memory.filter_lacks(text)
  }
}

///|
/// The query, the limit and the filter from the words of a search command.
///
/// The query is the rest of the line, so `search red apple` looks for those
/// two words together rather than for the word "red".
fn query_filter_and_k(
  words : Array[String],
) -> (String, Int32, @tesseract_memory.MetadataFilter?) {
  let mut k = 3
  let conditions : Array[@tesseract_memory.MetadataFilter] = []
  let query_parts : Array[String] = []
  let mut i = 1
  while i < words.length() {
    if words[i] == "-k" && i + 1 < words.length() {
      k = @tesseract.parse_int(words[i + 1]).unwrap_or(3)
      i = i + 1
    } else if words[i] == "--where" && i + 1 < words.length() {
      conditions.push(condition_of(words[i + 1]))
      i = i + 1
    } else if words[i] == "--without" && i + 1 < words.length() {
      conditions.push(exclusion_of(words[i + 1]))
      i = i + 1
    } else if words[i] == "--kind" && i + 1 < words.length() {
      conditions.push(
        @tesseract_memory.filter_equals(
          @tesseract_memory.KIND_LABEL,
          words[i + 1],
        ),
      )
      i = i + 1
    } else {
      query_parts.push(words[i])
    }
    i = i + 1
  }
  let filter = if conditions.length() == 0 {
    None
  } else if conditions.length() == 1 {
    Some(conditions[0])
  } else {
    Some(@tesseract_memory.filter_all(conditions))
  }
  (query_parts.join(" "), k, filter)
}

///|
/// Whether this command is the tour.
///
/// The tour is the one command that writes a handful of entries into the store
/// it is given, so a binary whose store is a file has to know it is coming.
pub fn is_demo(text : String) -> Bool {
  let words = split_ws(text)
  words.length() > 0 && words[0] == "demo"
}

///|
/// The short tour, on a manual clock so every step is deterministic.
///
/// The tour writes into the store it is given, so a store that outlives the
/// process should not be the one it is shown on: the entries it leaves behind
/// would be in the file the next run opens.
pub fn demo(m : @tesseract_memory.Memory) -> Unit {
  out("a short-term memory, on a clock that only moves when it is told")
  out("")
  out("1. remember three things")
  ignore(
    m.put_with_ttl(
      "greeting",
      "hello there, general kenobi",
      @tesseract_memory.ttl_sliding(5000L),
    ),
  )
  ignore(
    m.put_with_ttl(
      "note",
      "the cat sat on the mat",
      @tesseract_memory.ttl_absolute(5000L),
    ),
  )
  ignore(m.put("shape", "{\"name\":\"ada\",\"age\":36}"))
  out("   keys -> " + m.keys().join(", "))
  out("")
  out("2. find the entries that are like 'cat'")
  out("   (the store's similarity, jaccard: shared words over combined words)")
  for hit in m.search("cat", 3) {
    out(
      "   " + hit.key() + "  " + format_score(hit.score()) + "  " + hit.value(),
    )
  }
  out("")
  out("3. compare by shape instead of by words")
  out("   (structure: shared leaf paths over combined leaf paths)")
  let shape_query = "{\"name\":\"x\"}"
  for entry in m.entries() {
    let score = @tesseract_memory.similarity_score(
      shape_query,
      entry.value(),
      @tesseract_memory.similarity_structure(),
    )
    if score > 0.0 {
      out(
        "   " + entry.key() + "  " + format_score(score) + "  " + entry.value(),
      )
    }
  }
  out("")
  out("4. read the greeting, so its sliding deadline moves")
  ignore(m.advance(4000L))
  ignore(m.get("greeting"))
  out("   t+4000ms: greeting read, so its deadline moved to t+9000ms")
  ignore(m.advance(2000L))
  out("")
  out("5. the sliding entry is still there; the absolute one is not")
  out("   t+6000ms: greeting -> " + render(m.get("greeting")))
  out(
    "   t+6000ms: note     -> " +
    render(m.get("note")) +
    "  (deadline was t+5000ms)",
  )
  out("")
  out("6. when the store is full, the least recently used entry goes")
  let small = @tesseract_memory.new_memory_with_clock(
    @tesseract_memory.default_config()
    .with_capacity(2)
    .with_eviction(@tesseract_memory.evict_lru()),
    @tesseract_memory.memory_clock_manual(0L),
  )
  ignore(small.put("first", "1"))
  ignore(small.advance(100L))
  ignore(small.put("second", "2"))
  ignore(small.advance(100L))
  ignore(small.get("first"))
  ignore(small.put("third", "3"))
  out(
    "   keys -> " +
    small.keys().join(", ") +
    "   (first was read, so second went)",
  )
  out("")
  out("7. a scope is a partition of the keyspace, not a second store")
  ignore(m.scope("work").put("todo", "ship 0.1.7"))
  ignore(m.scope("work").put("greeting", "hello from the work scope"))
  out("   scopes    -> " + m.scopes().join(", "))
  out(
    "   work keys -> " +
    m.scope("work").keys().join(", ") +
    "   (the default scope cannot see them)",
  )
  out("   the default scope still has: " + m.keys().join(", "))
  out("")
  out("8. the store, and what it did")
  let s = m.stats()
  out(
    "   size      " + m.size().to_string() + " of " + m.capacity().to_string(),
  )
  out(bytes_line(m, "   "))
  out("   puts      " + s.puts.to_string())
  out("   gets      " + s.gets.to_string())
  out("   hits      " + s.hits.to_string())
  out("   misses    " + s.misses.to_string())
  out("   evictions " + s.evictions.to_string())
  out("   expired   " + s.expirations.to_string())
}

///|
/// A value, or the word that says there was none.
fn render(value : String?) -> String {
  match value {
    None => "(nothing)"
    Some(v) => v
  }
}

///|
/// A score to three decimals.
fn format_score(score : Double) -> String {
  let scaled = (score * 1000.0).round().to_int64()
  (scaled / 1000L).to_string() + "." + @tesseract.pad_number(scaled % 1000L, 3)
}

///|
/// The byte total, and the budget it is measured against.
///
/// A budget of zero is no budget, and "of 0" would read like a store that is
/// over its limit by everything it holds. So the limit says what it is.
///
/// The total is the **store's**: the budget is spent across every scope, so
/// this is the number of the whole pool and not of one partition of it.
fn bytes_line(m : @tesseract_memory.Memory, indent : String) -> String {
  let used = m.size_bytes().to_string()
  let limit = m.max_bytes()
  if limit == 0L {
    indent + "bytes     " + used + " (no limit)"
  } else {
    indent + "bytes     " + used + " of " + limit.to_string()
  }
}
