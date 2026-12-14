///|
/// The command layer over a real memory.
///
/// The layer is the seam between the memory and the person at the keyboard:
/// it turns text into a command, and a command into a change to a store. A
/// test that only checked the parsing would not catch a command that ran and
/// did the wrong thing to the store, so these go all the way through to the
/// memory and back.
///
/// The clock is manual, so every boundary here is a number rather than a
/// race.

///|
/// The options and the commands of a session.
fn session(
  argv : Array[String],
) -> (@tesseract_memory_cli.Options, Array[String]) {
  @tesseract_memory_cli.parse_session(argv)
}

///|
/// The usage a command is run under.
///
/// The layer prints the usage when a command is not one it knows, so a test
/// that runs a command needs one to hand it. This one is empty on purpose:
/// what it says is not what these tests are about.
fn usage() -> @tesseract_memory_cli.Usage {
  @tesseract_memory_cli.usage("", [], [])
}

///|
/// A session's options build the store the commands then write to.
///
/// The options are not a description of the store: they are the store's
/// configuration. A command that wrote into a store built from different
/// options would be a command doing the wrong thing in a way no parsing test
/// would ever see.
test "a session's options build the store the commands then write to" {
  let (options, commands) = session([
    "--capacity", "10", "--scope", "work", "put a hello",
  ])
  assert_eq(options.capacity, 10)
  assert_eq(options.scope_name, "work")
  assert_eq(commands.length(), 1)
  // The options become the store's configuration.
  let m = @tesseract_memory.new_memory_with_clock(
    options.config(),
    @tesseract_memory.memory_clock_manual(0L),
  )
  let scope = m.scope(options.scope_name)
  ignore(@tesseract_memory_cli.run_command(m, scope, "put a hello", usage()))
  assert_eq(m.scope("work").get("a"), Some("hello"))
  // And it wrote where the options said, not where the command started.
  assert_eq(m.scope("default").get("a"), None)
}

///|
/// The layer reads a number the way the core reads it.
///
/// The value of an option is read with the core's own integer parser, so the
/// two agree on what an integer is — and on what is not one. A layer that
/// parsed numbers its own way would answer a value the core cannot read
/// differently from the core, and the answer would be a capacity nobody
/// asked for.
test "the layer reads a number the way the core reads it" {
  assert_eq(@tesseract.parse_int("12"), Some(12))
  assert_eq(@tesseract.parse_int("twelve"), None)
  let (good, _) = session(["--capacity", "12"])
  assert_eq(good.capacity, 12)
  // A value the core cannot read leaves the option where it was.
  let (bad, _) = session(["--capacity", "twelve"])
  assert_eq(bad.capacity, @tesseract_memory_cli.default_options().capacity)
}

///|
/// A command is split into its words on whitespace, however much of it there
/// is.
///
/// The layer splits the command itself, and a binary that has a command of
/// its own needs the same split — so the split is public, and a binary that
/// added a command would not have to guess where the words begin.
test "a command's words are split on whitespace, however many there are" {
  assert_eq(@tesseract_memory_cli.words_of("  put   a  hello "), [
    "put", "a", "hello",
  ])
  assert_eq(@tesseract_memory_cli.words_of("put"), ["put"])
  assert_eq(@tesseract_memory_cli.words_of("   "), [])
}

///|
/// The tour is the one command that writes a handful of entries into the
/// store it is given.
///
/// A binary whose store is a file has to know the tour is coming, because the
/// tour leaves entries behind in it. So the layer says which command is the
/// tour, and the binary asks.
test "the tour is named, and nothing else is" {
  assert_true(@tesseract_memory_cli.is_demo("demo"))
  assert_true(@tesseract_memory_cli.is_demo("  demo "))
  assert_false(@tesseract_memory_cli.is_demo("put a hello"))
  assert_false(@tesseract_memory_cli.is_demo(""))
}

///|
/// A quoted run is one word, and the quotes are not part of it.
///
/// This is the whole of the fix: a key with spaces in it can be written down
/// and addressed, and the quotes are the marks that say so.
test "a quoted run is one word, and the quotes are not part of it" {
  assert_eq(@tesseract_memory_cli.words_of("get \"where the build lives\""), [
    "get", "where the build lives",
  ])
  assert_eq(
    @tesseract_memory_cli.words_of("put \"where the build lives\" a value"),
    ["put", "where the build lives", "a", "value"],
  )
}

///|
/// A quote in the middle of a word is an ordinary character.
///
/// This is what a JSON value is: a word that begins with a brace and carries
/// quotes of its own. The quotes belong to the value, and a tokenizer that
/// took them for its own would store a different text than the one that was
/// typed.
test "a quote in the middle of a word is an ordinary character" {
  assert_eq(
    @tesseract_memory_cli.words_of("put a {\"name\":\"ada\",\"age\":36}"),
    ["put", "a", "{\"name\":\"ada\",\"age\":36}"],
  )
}

///|
/// A quote with no partner is a quote character.
///
/// A run that is never closed cannot end, so the only text left to make is
/// the text there is. Taking the rest of the line for a run that never ends
/// would throw the value away without saying so.
test "a quote with no partner is a quote character" {
  assert_eq(@tesseract_memory_cli.words_of("put k \""), ["put", "k", "\""])
  assert_eq(@tesseract_memory_cli.words_of("get \"two words"), [
    "get", "\"two", "words",
  ])
}

///|
/// A quote inside a quoted run is written with a backslash.
///
/// The run is one word, and a quote inside it is part of that word.
test "a quote inside a quoted run is written with a backslash" {
  assert_eq(@tesseract_memory_cli.words_of("put \"a \\\" b\" c"), [
    "put", "a \" b", "c",
  ])
}

///|
/// A character outside the basic plane stays one character.
///
/// The emoji is two code units in the runtime's string and one character to a
/// reader. A walk that stops at code units has to say where the character
/// ends, or it writes half of one and the half comes back as a question mark.
test "a character outside the basic plane stays one character" {
  assert_eq(@tesseract_memory_cli.words_of("苹果 手机 🍎"), [
    "苹果", "手机", "🍎",
  ])
}

///|
/// A key with spaces in it is put and read back.
///
/// The command layer is the only thing that can make a key with spaces, and
/// the store is what has to keep it — so the test goes all the way through to
/// the memory and back.
test "a key with spaces in it is put and read back" {
  let options = @tesseract_memory_cli.default_options()
  let m = @tesseract_memory.new_memory_with_clock(
    options.config(),
    @tesseract_memory.memory_clock_manual(0L),
  )
  let scope = m.scope("default")
  ignore(
    @tesseract_memory_cli.run_command(
      m,
      scope,
      "put \"where the build lives\" src/",
      usage(),
    ),
  )
  assert_eq(m.scope("default").get("where the build lives"), Some("src/"))
  ignore(
    @tesseract_memory_cli.run_command(
      m,
      scope,
      "get \"where the build lives\"",
      usage(),
    ),
  )
}

///|
/// A command that names one key refuses the words it was given.
///
/// `del two words` used to delete the key `two` and say nothing about the
/// word it had thrown away. Now it refuses, and neither key is touched: the
/// one it could have deleted and the one the reader meant.
test "a command that names one key refuses the words it was given" {
  let options = @tesseract_memory_cli.default_options()
  let m = @tesseract_memory.new_memory_with_clock(
    options.config(),
    @tesseract_memory.memory_clock_manual(0L),
  )
  let scope = m.scope("default")
  ignore(@tesseract_memory_cli.run_command(m, scope, "put two v2", usage()))
  ignore(
    @tesseract_memory_cli.run_command(m, scope, "put \"two words\" v", usage()),
  )
  ignore(@tesseract_memory_cli.run_command(m, scope, "del two words", usage()))
  assert_eq(m.scope("default").get("two"), Some("v2"))
  assert_eq(m.scope("default").get("two words"), Some("v"))
}

///|
/// A quoted value is one word too, and the quotes are not part of it.
///
/// The value is the rest of the line, so a quoted value is stored without its
/// quotes: `put a "hello world"` stores `hello world` and not `"hello world"`.
/// It is the same change the key gets, and it is a change: a value that was
/// typed with quotes around it comes back without them.
test "a quoted value is one word too, and the quotes are not part of it" {
  assert_eq(@tesseract_memory_cli.words_of("put a \"hello world\""), [
    "put", "a", "hello world",
  ])
}

///|
/// A scope command that names one scope refuses the words it was given.
///
/// `scope work extra` used to switch to `work` and say nothing about the word
/// it had thrown away. Now it refuses, and the reader is in the scope they
/// were in.
test "a scope command that names one scope refuses the words it was given" {
  let options = @tesseract_memory_cli.default_options()
  let m = @tesseract_memory.new_memory_with_clock(
    options.config(),
    @tesseract_memory.memory_clock_manual(0L),
  )
  let after = @tesseract_memory_cli.run_command(
    m,
    m.scope("default"),
    "scope work extra",
    usage(),
  )
  assert_eq(after.name(), "default")
}

///|
/// Asking what a key said before is not a use of it.
///
/// A report should not change what it reports: the versions command reads the
/// entry without counting a hit, so a store that is being watched is not being
/// warmed by the watching. A `get` is a use, and it says so.
test "asking what a key said before is not a use of it" {
  let options = @tesseract_memory_cli.default_options()
  let m = @tesseract_memory.new_memory_with_clock(
    options.config(),
    @tesseract_memory.memory_clock_manual(0L),
  )
  let scope = m.scope("default")
  ignore(@tesseract_memory_cli.run_command(m, scope, "put k value", usage()))
  ignore(@tesseract_memory_cli.run_command(m, scope, "versions k", usage()))
  let after = match m.entry("k") {
    None => abort("the entry did not come back")
    Some(e) => e
  }
  assert_eq(after.hits(), 0L)
  // And a read is a use.
  ignore(@tesseract_memory_cli.run_command(m, scope, "get k", usage()))
  let read = match m.entry("k") {
    None => abort("the entry did not come back")
    Some(e) => e
  }
  assert_eq(read.hits(), 1L)
}

///|
/// A fork command forks the store, and the commands after it work in the fork.
///
/// The fork takes everything the store held at that moment, and the root keeps
/// its own entries: the two lines are separate, so a command after the fork
/// cannot reach what the root holds.
test "a fork command forks the store, and the commands after it work in the fork" {
  let options = @tesseract_memory_cli.default_options()
  let m = @tesseract_memory.new_memory_with_clock(
    options.config(),
    @tesseract_memory.memory_clock_manual(0L),
  )
  let scope = m.scope("default")
  ignore(@tesseract_memory_cli.run_command(m, scope, "put k root", usage()))
  ignore(@tesseract_memory_cli.run_command(m, scope, "fork feature", usage()))
  ignore(@tesseract_memory_cli.run_command(m, scope, "put k branch", usage()))
  assert_eq(m.get("k"), Some("branch"))
  assert_eq(m.current_branch(), "feature")
  // And the root is exactly where the fork left it.
  ignore(@tesseract_memory_cli.run_command(m, scope, "branch main", usage()))
  assert_eq(m.get("k"), Some("root"))
  assert_eq(m.current_branch(), "main")
}

///|
/// The branch commands are the ones a file cannot keep.
///
/// A binary whose memory lives in a file refuses them: the file carries one
/// environment, and a branch written into it would come back with the edge to
/// its parent lost. So the layer says which commands those are, and the
/// binary that cannot keep them refuses them before the work is done.
test "the branch commands are the ones a file cannot keep" {
  assert_true(@tesseract_memory_cli.is_branch("fork feature"))
  assert_true(@tesseract_memory_cli.is_branch("branch feature"))
  assert_true(@tesseract_memory_cli.is_branch("branches"))
  assert_false(@tesseract_memory_cli.is_branch("put k v"))
  assert_false(@tesseract_memory_cli.is_branch(""))
}

///|
/// A branch command that names one branch refuses the words it was given.
///
/// `branch work extra` must not switch to `work` and say nothing about the
/// word it had thrown away — the same rule the scope command follows.
test "a branch command that names one branch refuses the words it was given" {
  let options = @tesseract_memory_cli.default_options()
  let m = @tesseract_memory.new_memory_with_clock(
    options.config(),
    @tesseract_memory.memory_clock_manual(0L),
  )
  ignore(
    @tesseract_memory_cli.run_command(
      m,
      m.scope("default"),
      "fork feature",
      usage(),
    ),
  )
  ignore(
    @tesseract_memory_cli.run_command(
      m,
      m.scope("default"),
      "branch feature extra",
      usage(),
    ),
  )
  assert_eq(m.current_branch(), "feature")
}

///|
/// An empty key is a word, and the store decides what it holds.
///
/// The quoting can make one, and the memory takes it: a key is text, and the
/// library has no rule against an empty one. The markdown document is a
/// different matter, and the writer there refuses it.
test "an empty key is a word, and the store decides what it holds" {
  assert_eq(@tesseract_memory_cli.words_of("put \"\" v"), ["put", "", "v"])
  let options = @tesseract_memory_cli.default_options()
  let m = @tesseract_memory.new_memory_with_clock(
    options.config(),
    @tesseract_memory.memory_clock_manual(0L),
  )
  ignore(
    @tesseract_memory_cli.run_command(
      m,
      m.scope("default"),
      "put \"\" v",
      usage(),
    ),
  )
  assert_eq(m.scope("default").get(""), Some("v"))
}
