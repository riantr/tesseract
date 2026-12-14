///|
/// The markdown notes format: the round trip, the refusals, and what a notes
/// entry carries.
///
/// These tests do not touch a file. The format is a pair of pure functions —
/// a memory to text, text to memory — so the file is somebody else's test. What
/// is tested here is the thing that can silently go wrong: a value that comes
/// back changed, a document that reads as a shorter memory instead of as a
/// broken one, and a value that the format cannot carry at all.

///|
/// A memory on a manual clock at a fixed instant, so that anything these tests
/// compare against time is a number rather than a race.
fn notes_memory() -> @tesseract_memory.Memory {
  @tesseract_memory.new_memory_with_clock(
    @tesseract_memory.default_config(),
    @tesseract_memory.memory_clock_manual(1000L),
  )
}

///|
/// The entry with a given key, or `None`.
fn find_entry(
  entries : Array[@tesseract_memory.Entry],
  key : String,
) -> @tesseract_memory.Entry? {
  for entry in entries {
    if entry.key() == key {
      return Some(entry)
    }
  }
  None
}

///|
/// A document written by hand, the way an agent would write one.
const HAND_WRITTEN : String = "---\ntesseract-memory: markdown-1\nclock: manual\nnow: 12345\n---\n\n## default\n\n### greeting\n\nhello **world**\n\n### multi\n\nfirst\n\nsecond\n<!-- tesseract-memory: end -->\n"

///|
/// Every value the store can hold comes back byte for byte.
///
/// The cases are the ones a markdown table cannot carry and a naive writer would
/// quietly change: a line break, a heading inside the note, a code fence, a pipe,
/// a leading backslash, leading and trailing spaces, and text outside ASCII.
test "every value the store can hold round-trips exactly" {
  let memory = notes_memory()
  let cases : Array[(String, String)] = [
    ("plain", "hello"),
    ("lines", "line one\nline two\n\nline four"),
    ("fence", "```\ncode with ## inside\n```"),
    ("pipes", "a | b | c"),
    ("heading-like", "### not a heading\nstill here"),
    ("backslash", "\\## x"),
    ("spaces", "  indented\ntrailing   "),
    ("unicode", "中文 · emoji"),
    ("empty", ""),
  ]
  for (key, value) in cases {
    assert_true(memory.put(key, value))
  }
  let doc = match @tesseract_memory_db.markdown_of(memory) {
    Ok(text) => text
    Err(message) => abort("the memory could not be rendered: " + message)
  }
  // The document has to look like the format it claims to be.
  assert_true(doc.has_prefix("---\ntesseract-memory: markdown-2\n"))
  assert_true(doc.has_suffix("<!-- tesseract-memory: end -->\n"))
  let back = match @tesseract_memory_db.parse_markdown(doc, 1000L) {
    Ok(d) => d
    Err(message) => abort("the document did not parse back: " + message)
  }
  assert_eq(back.entries().length(), cases.length())
  for (key, value) in cases {
    let entry = match find_entry(back.entries(), key) {
      None => abort("the entry '" + key + "' did not come back")
      Some(e) => e
    }
    assert_eq(entry.value(), value)
    assert_eq(entry.scope(), "default")
  }
}

///|
/// A document whose end is missing is refused, not read as a shorter memory.
///
/// This is the failure mode markdown brings and the checkpoint does not: a
/// truncated checkpoint has no header to read and is refused; a truncated table
/// still parses. The trailer is what makes this format refuse it too.
test "a truncated document is refused rather than read short" {
  let truncated = "---\ntesseract-memory: markdown-1\nclock: system\n---\n\n## default\n\n### k\n\nvalue\n"
  match @tesseract_memory_db.parse_markdown(truncated, 0L) {
    Ok(_) => assert_true(false)
    Err(message) => assert_true(message.contains("truncated"))
  }
  // The same document with its trailer is accepted, so the refusal is about the
  // trailer and not about anything else in it.
  let whole = truncated + "<!-- tesseract-memory: end -->\n"
  let doc = match @tesseract_memory_db.parse_markdown(whole, 0L) {
    Ok(d) => d
    Err(message) => abort("the whole document did not parse: " + message)
  }
  assert_eq(doc.entries().length(), 1)
}

///|
/// A document an agent wrote by hand parses, with notes semantics.
///
/// Nothing in the hand-written document says when the entry was added, whether
/// it expires, or how much it counts — because a note does not. The defaults are
/// therefore the semantics: never expires, no hits, full importance, never
/// pinned, and the manual clock's instant as the time it arrived.
test "a hand-written document parses with notes semantics" {
  let doc = match @tesseract_memory_db.parse_markdown(HAND_WRITTEN, 0L) {
    Ok(d) => d
    Err(message) => abort("a hand-written document did not parse: " + message)
  }
  assert_eq(doc.clock_is_manual(), true)
  assert_eq(doc.clock_now(), 12345L)
  assert_eq(doc.entries().length(), 2)
  let greeting = match find_entry(doc.entries(), "greeting") {
    None => abort("the greeting did not parse")
    Some(e) => e
  }
  assert_eq(greeting.value(), "hello **world**")
  assert_eq(greeting.added_at(), 12345L)
  assert_eq(greeting.last_seen(), 12345L)
  // A note never expires: a zero deadline with a zero window is the pair
  // `Entry::expired` reads as "no deadline at all".
  assert_eq(greeting.deadline(), 0L)
  assert_eq(greeting.window_ms(), 0L)
  assert_eq(greeting.sliding(), false)
  assert_eq(greeting.hits(), 0L)
  assert_eq(greeting.importance(), 1.0)
  assert_eq(greeting.pinned(), false)
  assert_eq(greeting.metadata().pairs().length(), 0)
  assert_eq(greeting.scope(), "default")
  // A blank line inside a note is a paragraph break in the note, and it stays.
  let multi = match find_entry(doc.entries(), "multi") {
    None => abort("the multi did not parse")
    Some(e) => e
  }
  assert_eq(multi.value(), "first\n\nsecond")
}

///|
/// A document that is not this format is refused, and says why.
test "a document with the wrong format id or clock is refused" {
  let wrong_id = "---\ntesseract-memory: markdown-9\nclock: system\n---\n<!-- tesseract-memory: end -->\n"
  match @tesseract_memory_db.parse_markdown(wrong_id, 0L) {
    Ok(_) => assert_true(false)
    Err(message) => assert_true(message.contains("markdown-9"))
  }
  // A document an older build wrote is still read: the format grew, and a
  // build that reads both is the one that can open a file either of them
  // wrote.
  let old_id = "---\ntesseract-memory: markdown-1\nclock: system\n---\n\n## default\n\n### k\n\nvalue\n<!-- tesseract-memory: end -->\n"
  let doc = match @tesseract_memory_db.parse_markdown(old_id, 0L) {
    Ok(d) => d
    Err(message) =>
      abort("a document an older build wrote did not parse: " + message)
  }
  assert_eq(doc.entries().length(), 1)
  let no_clock = "---\ntesseract-memory: markdown-1\n---\n<!-- tesseract-memory: end -->\n"
  match @tesseract_memory_db.parse_markdown(no_clock, 0L) {
    Ok(_) => assert_true(false)
    Err(message) => assert_true(message.contains("clock"))
  }
  let manual_without_now = "---\ntesseract-memory: markdown-1\nclock: manual\n---\n<!-- tesseract-memory: end -->\n"
  match @tesseract_memory_db.parse_markdown(manual_without_now, 0L) {
    Ok(_) => assert_true(false)
    Err(message) => assert_true(message.contains("now"))
  }
  // Not a document at all.
  match @tesseract_memory_db.parse_markdown("just some text\n", 0L) {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
}

///|
/// A file written with Windows line endings reads back with `\n`.
///
/// The alternative is a `\r` at the end of every value, which is the kind of
/// thing that only shows up when somebody diffs the file on two machines.
test "CRLF line endings normalise to \\n" {
  let crlf = HAND_WRITTEN.replace_all(old="\n", new="\r\n")
  let doc = match @tesseract_memory_db.parse_markdown(crlf, 0L) {
    Ok(d) => d
    Err(message) => abort("a CRLF document did not parse: " + message)
  }
  let greeting = match find_entry(doc.entries(), "greeting") {
    None => abort("the greeting did not parse")
    Some(e) => e
  }
  assert_eq(greeting.value(), "hello **world**")
  let multi = match find_entry(doc.entries(), "multi") {
    None => abort("the multi did not parse")
    Some(e) => e
  }
  assert_eq(multi.value(), "first\n\nsecond")
}

///|
/// The writer refuses a value the format cannot carry, instead of losing it.
///
/// A value of nothing but whitespace has no trimmed form left, so the reader
/// would return `""` — a different value. Writing it anyway would be a silent
/// loss, which is the one thing this format may not do.
test "a value the format cannot carry is refused by the writer" {
  let memory = notes_memory()
  assert_true(memory.put("spaces", "   "))
  match @tesseract_memory_db.markdown_of(memory) {
    Ok(_) => assert_true(false)
    Err(message) => assert_true(message.contains("spaces"))
  }
}

///|
/// A named scope becomes a heading, and comes back as the same scope.
test "a named scope is a heading and comes back as a scope" {
  let memory = notes_memory()
  assert_true(memory.scope("notes").put("k", "v"))
  let doc = match @tesseract_memory_db.markdown_of(memory) {
    Ok(text) => text
    Err(message) => abort("the memory could not be rendered: " + message)
  }
  assert_true(doc.contains("## notes"))
  let back = match @tesseract_memory_db.parse_markdown(doc, 1000L) {
    Ok(d) => d
    Err(message) => abort("the document did not parse back: " + message)
  }
  assert_eq(back.entries().length(), 1)
  assert_eq(back.entries()[0].scope(), "notes")
  assert_eq(back.entries()[0].key(), "k")
  assert_eq(back.entries()[0].value(), "v")
}

///|
/// Loading a document replaces what the store held.
test "loading a document replaces what the store held" {
  let memory = notes_memory()
  assert_true(memory.put("gone", "old"))
  let loaded = match
    @tesseract_memory_db.load_markdown_into(memory, HAND_WRITTEN) {
    Ok(n) => n
    Err(message) => abort("the document could not be loaded: " + message)
  }
  assert_eq(loaded, 2)
  assert_eq(memory.contains("gone"), false)
  assert_eq(memory.get("greeting"), Some("hello **world**"))
}

///|
/// A failed load leaves the store exactly as it was.
///
/// The checkpoint makes the same promise, and for the same reason: a reload that
/// emptied the store and then failed would leave the caller with nothing and an
/// error, and those two together are worse than either of them.
test "a failed load leaves the store untouched" {
  let memory = notes_memory()
  assert_true(memory.put("kept", "value"))
  let truncated = "---\ntesseract-memory: markdown-1\nclock: system\n---\n\n## default\n\n### only\n\nbody\n"
  match @tesseract_memory_db.load_markdown_into(memory, truncated) {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
  assert_eq(memory.contains("kept"), true)
  assert_eq(memory.size(), 1)
}

///|
/// A scratch path that ends in `.md`, so the format is decided by the name.
fn scratch_md(name : String) -> String {
  "tesseract_memory_db_test_" + name + ".md"
}

///|
/// The format is the path's name, and only the name.
///
/// It is a default rather than a rule — `--format` overrides it — but a name
/// nobody expected has to land somewhere, and the checkpoint is where every
/// store landed before there was a choice.
test "the format is decided by the path's name" {
  assert_eq(@tesseract_memory_db.format_of_path("a.db").name(), "checkpoint")
  assert_eq(@tesseract_memory_db.format_of_path("notes.md").name(), "markdown")
  assert_eq(@tesseract_memory_db.format_of_path("NOTES.MD").name(), "markdown")
  assert_eq(
    @tesseract_memory_db.format_of_path("notes.markdown").name(),
    "markdown",
  )
  assert_eq(
    @tesseract_memory_db.format_of_path("notes.txt").name(),
    "checkpoint",
  )
  assert_eq(@tesseract_memory_db.format_of_path("md").name(), "checkpoint")
}

///|
/// A markdown store writes a real file, and reads it back.
///
/// The fixture writes the file rather than comparing strings in memory, because
/// the thing that can break is the crossing: a document that renders perfectly
/// and reads back wrong is exactly the failure this format's test has to catch.
test "a markdown store writes a file and reads it back" {
  let path = scratch_md("roundtrip")
  remove(path)
  let store = match
    @tesseract_memory_db.open_with_format(
      path,
      config(10),
      @tesseract_memory.memory_clock_manual(500L),
      @tesseract_memory_db.Markdown,
    ) {
    Ok(s) => s
    Err(message) => abort("the store did not open: " + message)
  }
  match store.put("k", "v") {
    Ok(true) => ()
    Ok(false) => abort("the store refused a write it should have taken")
    Err(message) => abort("the write could not be checkpointed: " + message)
  }
  assert_eq(store.get("k"), Some("v"))
  assert_true(@xfs.path_exists(path))
  let text = @xfs.read_file_to_string(path)
  assert_true(text.has_prefix("---\ntesseract-memory: markdown-2\n"))
  assert_true(text.has_suffix("<!-- tesseract-memory: end -->\n"))
  // Reopening by the path's own name is what a person does, and it has to land
  // in the markdown format without being told.
  let again = match @tesseract_memory_db.open(path, config(10)) {
    Ok(s) => s
    Err(message) => abort("the store did not reopen: " + message)
  }
  assert_eq(again.get("k"), Some("v"))
  assert_eq(again.size(), 1)
  // The clock came back with the document, as a checkpoint's does.
  assert_eq(again.memory().clock().is_manual(), true)
  assert_eq(again.memory().clock().read(), 500L)
  remove(path)
}

///|
/// A `.md` path with no file is a new empty store, and the first write creates
/// the file.
test "a markdown path with no file starts empty and is created by the first write" {
  let path = scratch_md("fresh")
  remove(path)
  assert_eq(@xfs.path_exists(path), false)
  let store = match
    @tesseract_memory_db.open_with_format(
      path,
      config(10),
      @tesseract_memory.memory_clock_manual(0L),
      @tesseract_memory_db.Markdown,
    ) {
    Ok(s) => s
    Err(message) => abort("a path with no file was refused: " + message)
  }
  assert_eq(store.size(), 0)
  match store.put("a", "b") {
    Ok(_) => ()
    Err(message) => abort("the first write failed: " + message)
  }
  assert_eq(@xfs.path_exists(path), true)
  remove(path)
}

///|
/// A checkpoint file is **not** a markdown document, and opening it as one is
/// refused rather than read as an empty memory.
///
/// This is the failure mode the two formats share a path space for: a `.db` read
/// as text is noise, and a store that accepted the noise would start empty and
/// then overwrite the checkpoint on its first command.
test "a checkpoint file cannot be opened as a markdown document" {
  let db = scratch("as_markdown")
  remove(db)
  let checkpoint = open_at(db, 10, 100L)
  match checkpoint.put("k", "v") {
    Ok(_) => ()
    Err(message) => abort("the checkpoint write failed: " + message)
  }
  assert_eq(@xfs.path_exists(db), true)
  match
    @tesseract_memory_db.open_with_format(
      db,
      config(10),
      @tesseract_memory.memory_clock_system(),
      @tesseract_memory_db.Markdown,
    ) {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
  // And the checkpoint is still intact after the refusal.
  let reread = open_at(db, 10, 100L)
  assert_eq(reread.get("k"), Some("v"))
  remove(db)
}

///|
/// A key with spaces in it survives the file.
///
/// The key is the one a hand-written document carries — `### where the build
/// lives` — so the whole path has to work: the store takes the key, the
/// document holds it, and the document read back gives the same key back. A
/// key the store takes and the document cannot hold is a key that is lost
/// the moment the store is written.
test "a key with spaces in it survives the file" {
  let path = scratch_md("multiword")
  remove(path)
  let store = match
    @tesseract_memory_db.open_with_format(
      path,
      config(10),
      @tesseract_memory.memory_clock_manual(500L),
      @tesseract_memory_db.Markdown,
    ) {
    Ok(s) => s
    Err(message) => abort("the store did not open: " + message)
  }
  match store.put("where the build lives", "in src/") {
    Ok(_) => ()
    Err(message) => abort("the write failed: " + message)
  }
  // The heading carries the key as it is.
  let text = @xfs.read_file_to_string(path)
  assert_true(text.contains("### where the build lives\n"))
  // And it comes back out of the file under the same name.
  let again = match @tesseract_memory_db.open(path, config(10)) {
    Ok(s) => s
    Err(message) => abort("the store did not reopen: " + message)
  }
  assert_eq(again.get("where the build lives"), Some("in src/"))
  assert_eq(again.size(), 1)
  remove(path)
}

///|
/// A key the document cannot hold is refused.
///
/// A key with a line break in it would end its own heading, and a key with
/// spaces around it would come back trimmed — so the store would hold one
/// key and the document would hold another. The writer says so instead of
/// writing a heading that means something else.
test "a key the document cannot hold is refused" {
  let memory = notes_memory()
  assert_true(memory.put("two\nlines", "v"))
  match @tesseract_memory_db.markdown_of(memory) {
    Ok(_) => assert_true(false)
    Err(message) => assert_true(message.contains("line break"))
  }
  // And the same for a key with spaces around it.
  let other = notes_memory()
  assert_true(other.put(" padded ", "v"))
  match @tesseract_memory_db.markdown_of(other) {
    Ok(_) => assert_true(false)
    Err(message) => assert_true(message.contains("spaces around"))
  }
}

///|
/// A key with nothing in it is refused by the writer.
///
/// An empty key cannot be a heading, so the document cannot carry it — and a
/// document that carried it under another name would lose the entry.
test "a key with nothing in it is refused by the writer" {
  let memory = notes_memory()
  assert_true(memory.put("", "v"))
  match @tesseract_memory_db.markdown_of(memory) {
    Ok(_) => assert_true(false)
    Err(message) => assert_true(message.contains("no key"))
  }
}

///|
/// The versions of an entry round-trip through the document.
///
/// A note that has been rewritten keeps what it said before, and the document
/// is where that history lives: the version is written under a heading of its
/// own, and read back as the version it was.
test "the versions of an entry round-trip through the document" {
  let memory = notes_memory()
  assert_true(memory.put("k", "first"))
  assert_true(memory.put("k", "second"))
  let doc = match @tesseract_memory_db.markdown_of(memory) {
    Ok(text) => text
    Err(message) => abort("the memory could not be rendered: " + message)
  }
  // The version is in the document, under a heading of its own.
  assert_true(doc.contains("### k\n\nsecond\n\n#### was\n\nfirst\n"))
  let back = match @tesseract_memory_db.parse_markdown(doc, 1000L) {
    Ok(d) => d
    Err(message) => abort("the document did not parse back: " + message)
  }
  let entry = match find_entry(back.entries(), "k") {
    None => abort("the entry did not come back")
    Some(e) => e
  }
  assert_eq(entry.value(), "second")
  assert_eq(entry.versions(), ["first"])
}

///|
/// A document whose manual clock stood at **zero** parses.
///
/// Zero is where a manual clock starts, and `cmd/memory_db --manual-clock`
/// starts there — so the document that command writes has `now: 0` in it, and
/// a reader that treated a zero as "no instant given" would refuse a document
/// the writer had just written. The instant and its absence are two different
/// things, and only one of them is missing.
test "a document whose manual clock stood at zero parses" {
  let doc = "---\ntesseract-memory: markdown-2\nclock: manual\nnow: 0\n---\n\n## default\n\n### k\n\nv\n\n<!-- tesseract-memory: end -->\n"
  let parsed = @tesseract_memory_db.parse_markdown(doc, 0L)
  assert_true(
    match parsed {
      Ok(_) => true
      Err(_) => false
    },
  )
  match parsed {
    Err(_) => ()
    Ok(d) => {
      assert_eq(d.clock_is_manual(), true)
      assert_eq(d.clock_now(), 0L)
      assert_eq(d.entries().length(), 1)
    }
  }
  // And a manual clock with **no** instant is still refused: that is the
  // case where the instant really is missing.
  let manual_without_now = "---\ntesseract-memory: markdown-2\nclock: manual\n---\n<!-- tesseract-memory: end -->\n"
  match @tesseract_memory_db.parse_markdown(manual_without_now, 0L) {
    Ok(_) => assert_true(false)
    Err(message) => assert_true(message.contains("now"))
  }
}

///|
/// A document with a version in it parses, and comes back byte-identical.
///
/// An agent that keeps its own notes may write the history itself, and the
/// reader has to read it the way it reads the writer's own — down to the byte.
test "a document with a version in it parses and comes back byte-identical" {
  let doc = "---\ntesseract-memory: markdown-2\nclock: manual\nnow: 1000\n---\n\n## default\n\n### k\n\nnow\n\n#### was\n\nbefore\n\n<!-- tesseract-memory: end -->\n"
  let parsed = match @tesseract_memory_db.parse_markdown(doc, 0L) {
    Ok(d) => d
    Err(message) => abort("the document did not parse: " + message)
  }
  let entry = match find_entry(parsed.entries(), "k") {
    None => abort("the entry did not come back")
    Some(e) => e
  }
  assert_eq(entry.value(), "now")
  assert_eq(entry.versions(), ["before"])
  // And it comes back out the way it went in.
  let memory = notes_memory()
  match @tesseract_memory_db.load_markdown_into(memory, doc) {
    Ok(_) => ()
    Err(message) => abort("the document did not load: " + message)
  }
  let again = match @tesseract_memory_db.markdown_of(memory) {
    Ok(text) => text
    Err(message) => abort("the memory could not be rendered: " + message)
  }
  assert_eq(again, doc)
}

///|
/// A version the document cannot carry refuses the whole document.
///
/// A version is a value like any other, and the document refuses a value that
/// is nothing but whitespace — so a ring that holds one refuses the write
/// rather than writing a document that would come back shorter than the
/// memory.
test "a version the document cannot carry refuses the whole document" {
  let memory = notes_memory()
  assert_true(memory.put("k", "   "))
  assert_true(memory.put("k", "second"))
  // The ring holds the whitespace-only value, and the document cannot carry it.
  match @tesseract_memory_db.markdown_of(memory) {
    Ok(_) => abort("a document that cannot carry a version was written")
    Err(message) => assert_true(message.contains("whitespace"))
  }
}

///|
/// A store writes its versions to the file and reads them back.
///
/// The ring lives in the memory and the document is what carries it, so the
/// path that matters is the whole one: write the key twice, save the file,
/// open it again, and ask what it said before.
test "a store writes its versions to the file and reads them back" {
  let path = scratch_md("versions")
  remove(path)
  let store = match
    @tesseract_memory_db.open_with_format(
      path,
      config(10),
      @tesseract_memory.memory_clock_manual(500L),
      @tesseract_memory_db.Markdown,
    ) {
    Ok(s) => s
    Err(message) => abort("the store did not open: " + message)
  }
  match store.put("k", "first") {
    Ok(_) => ()
    Err(message) => abort("the first write failed: " + message)
  }
  match store.put("k", "second") {
    Ok(_) => ()
    Err(message) => abort("the second write failed: " + message)
  }
  // The file holds both: the value and the version.
  let text = @xfs.read_file_to_string(path)
  assert_true(text.contains("### k\n\nsecond\n\n#### was\n\nfirst\n"))
  // And it comes back out of the file.
  let again = match @tesseract_memory_db.open(path, config(10)) {
    Ok(s) => s
    Err(message) => abort("the store did not reopen: " + message)
  }
  assert_eq(again.get("k"), Some("second"))
  assert_eq(again.versions_of("k"), ["first"])
  remove(path)
}

///|
/// A refused write leaves the file as it was.
///
/// The refusal happens before anything is written, so a store that cannot
/// carry a key does not leave a half-written document behind.
test "a refused write leaves the file as it was" {
  let path = scratch_md("refused")
  remove(path)
  let store = match
    @tesseract_memory_db.open_with_format(
      path,
      config(10),
      @tesseract_memory.memory_clock_manual(500L),
      @tesseract_memory_db.Markdown,
    ) {
    Ok(s) => s
    Err(message) => abort("the store did not open: " + message)
  }
  match store.put("two\nlines", "v") {
    Ok(_) => abort("a key with a line break in it was written")
    Err(message) => assert_true(message.contains("line break"))
  }
  assert_eq(@xfs.path_exists(path), false)
  remove(path)
}
