///|
/// The **markdown notes** format: a durable memory as a document.
///
/// This is the second format a durable memory can be kept in. It is not a
/// replacement for the checkpoint and it does not pretend to be one — the
/// checkpoint holds every field the memory tier has, and this holds the three
/// that are content. What it buys is the thing a checkpoint cannot give: a
/// person and an agent can read it, write it, and review it in a diff, with no
/// translator in between.
///
/// ## The document
///
/// ```text
/// ---
/// tesseract-memory: markdown-2
/// clock: manual
/// now: 1730000000000
/// ---
///
/// ## default
///
/// ### key
///
/// the value, as markdown, over as many lines as it has
/// ```
///
/// with one trailer as its last line:
///
/// ```text
/// <!-- tesseract-memory: end -->
/// ```
///
/// The front matter is the header the checkpoint's first cell is: the format
/// id, the clock, and — when the clock is manual — the instant it stood at.
///
/// **The trailer is not decoration.** A truncated markdown file still parses —
/// as a table with fewer rows — so a memory that lost half its entries would
/// read as "the entries I still have". The checkpoint refuses a file it cannot
/// read rather than half-reading it; this refuses a file whose end is missing,
/// for exactly that reason.
///
/// ## What it carries, and what it does not
///
/// | field | here |
/// |---|---|
/// | `scope`, `key`, `value` | the document — this is what it is for |
/// | `added_at`, `last_seen` | the clock's instant at the read |
/// | `deadline`, `window_ms`, `sliding` | **nothing**: a notes entry never expires |
/// | `hits` | `0` |
/// | `importance` | `1.0` |
/// | `metadata`, `pinned` | empty, `false` |
///
/// A deadline and a hit count are **telemetry**: they change on a read, and a
/// document that carried them would gain a line in the diff every time somebody
/// looked at it. That defeats the only reason to keep a memory in a document.
/// So the markdown format is a **notes** format, with notes semantics, and the
/// checkpoint stays the format for a memory that expires and evicts.
///
/// ## The rules that keep the round trip exact
///
/// **Line endings normalise to `\n`.** A value written on Windows and read here
/// comes back with `\n`. The checkpoint format keeps bytes exact; this one keeps
/// text exact.
///
/// **A value line that would be read as structure is escaped by one backslash.**
/// A value may legitimately contain a line like `### heading`, and an unescaped
/// one would end the entry early — silently, and in the middle of somebody's
/// note. A line that starts with a backslash is escaped too, so the transform
/// stays injective: escaping only some backslash-led lines would make `\## x`
/// and `## x` read back the same. The escape is markdown's own, so the file
/// still *renders* as the value it holds.
///
/// Anything the document cannot represent — a value that is nothing but
/// whitespace, a key with no text — is an **error** from the writer rather than
/// a silent loss. A memory that cannot be written exactly is a memory that must
/// not be written at all.
pub const MD_FORMAT_ID : String = "markdown-2"

///|
/// The last line of a markdown checkpoint, and the proof it was not truncated.
pub const MD_TRAILER : String = "<!-- tesseract-memory: end -->"

///|
/// What a markdown document says, read back.
///
/// The clock is reported rather than applied: `memory_clock_manual` and
/// `memory_clock_system` are chosen when a store is built, so the caller decides
/// before the store exists. This is the same split the checkpoint makes — the
/// file says which clock, `open_with_clock` decides what to do about it.
pub struct MarkdownDoc {
  clock_is_manual : Bool
  clock_now : Int64
  entries : Array[@tesseract_memory.Entry]
}

///|
/// Whether the document says its clock is manual.
pub fn MarkdownDoc::clock_is_manual(self : MarkdownDoc) -> Bool {
  self.clock_is_manual
}

///|
/// The instant a manual clock stood at, or `0` for a system clock.
pub fn MarkdownDoc::clock_now(self : MarkdownDoc) -> Int64 {
  self.clock_now
}

///|
/// The entries the document carries.
pub fn MarkdownDoc::entries(
  self : MarkdownDoc,
) -> Array[@tesseract_memory.Entry] {
  self.entries
}

///|
/// One value line, escaped so it cannot be read as structure.
///
/// The three cases are the ones that would change how the line is read: a
/// heading, the trailer, and a leading backslash — the last because escaping
/// only some backslash-led lines would make the transform lossy.
fn escape_body_line(line : String) -> String {
  if @tesseract.starts_with(line, "\\") ||
    @tesseract.starts_with(line, "##") ||
    line == MD_TRAILER {
    "\\" + line
  } else {
    line
  }
}

///|
/// The line `escape_body_line` was given, or the line itself when it was not one
/// of the three it escapes.
///
/// The inverse is exact: the writer escapes a leading backslash as well as a
/// heading, so a line that survives with a single backslash in front was
/// escaped exactly once.
fn unescape_body_line(line : String) -> String {
  if line == "\\" + MD_TRAILER {
    MD_TRAILER
  } else if @tesseract.starts_with(line, "\\") {
    let rest = @tesseract.slice(line, 1, line.length())
    if @tesseract.starts_with(rest, "\\") || @tesseract.starts_with(rest, "##") {
      rest
    } else {
      line
    }
  } else {
    line
  }
}

///|
/// True when a line holds nothing a reader would call content.
///
/// Blank is decided on the trimmed form, so a line of spaces separates two
/// paragraphs the way an empty line does — and a value that is *only* whitespace
/// therefore has nothing left after the trim, which is why the writer refuses
/// one.
fn is_blank(line : String) -> Bool {
  @tesseract.trim_ws(line) == ""
}

///|
/// True when the text can be a heading and come back as itself.
///
/// A heading is one line, so a line break in it ends the heading early, and
/// the spaces around it are trimmed when the heading is read back — so
/// neither can survive the round trip. A writer that wrote them anyway would
/// write a heading that says something else, and the key would come back
/// under a different name than the one it was stored under.
///
/// The **value** is a different matter and is not restricted this way: a value
/// may hold any number of line breaks, and the body carries them.
fn is_lossless_heading(text : String) -> Bool {
  !text.contains("\n") &&
  !text.contains("\r") &&
  @tesseract.trim_ws(text) == text
}

///|
/// A line with one trailing carriage return removed.
///
/// The document is split on `\n`, so a file written with CRLF line endings
/// leaves a `\r` at the end of every line. Removing it there is what makes the
/// normalisation a property of the format rather than a stray character in
/// every value.
fn strip_cr(line : String) -> String {
  let n = line.length()
  if n > 0 && line.at(n - 1) == '\r' {
    @tesseract.slice(line, 0, n - 1)
  } else {
    line
  }
}

///|
/// The rendered document, or the reason this memory cannot be one.
///
/// `Err` names the key it stopped at. A store holding a value the document
/// cannot carry is a store that would lose that value silently if this wrote
/// something anyway, so it writes nothing and says which entry was the problem.
pub fn markdown_of(memory : @tesseract_memory.Memory) -> Result[String, String] {
  let b = StringBuilder::StringBuilder()
  b.write_string("---\n")
  b.write_string("tesseract-memory: " + MD_FORMAT_ID + "\n")
  let clock = memory.clock()
  if clock.is_manual() {
    b.write_string("clock: manual\n")
    b.write_string("now: ")
    b.write_object(clock.read())
    b.write_string("\n")
  } else {
    b.write_string("clock: system\n")
  }
  b.write_string("---\n")
  for scope in memory.scopes() {
    if is_blank(scope) {
      return Err("a scope with no name cannot be a markdown heading")
    }
    if !is_lossless_heading(scope) {
      return Err(
        "a scope with spaces around it or a line break in it cannot be a " +
        "markdown heading: " +
        scope,
      )
    }
    b.write_string("\n## " + @tesseract.trim_ws(scope) + "\n")
    for entry in memory.scope(scope).entries() {
      let key = @tesseract.trim_ws(entry.key())
      if is_blank(key) {
        return Err("an entry with no key cannot be a markdown heading")
      }
      if !is_lossless_heading(entry.key()) {
        return Err(
          "a key with spaces around it or a line break in it cannot be a " +
          "markdown heading: " +
          entry.key(),
        )
      }
      b.write_string("\n### " + key + "\n\n")
      match write_value(b, key, entry.value()) {
        Err(message) => return Err(message)
        Ok(_) => ()
      }
      // The versions the entry has had: what it said before, newest first.
      // They are history and not entries, so they do not count towards
      // anything the store holds — but they are the reason the document is
      // worth more than the notes it holds.
      for version in entry.versions() {
        b.write_string("\n#### was\n\n")
        match write_value(b, key, version) {
          Err(message) => return Err(message)
          Ok(_) => ()
        }
      }
    }
  }
  b.write_string("\n" + MD_TRAILER + "\n")
  Ok(b.to_string())
}

///|
/// One value, as the lines of the document body.
///
/// The heading above has already emitted the one blank line that separates it
/// from the value, so exactly one line is written per value line and nothing is
/// written for an empty value. Writing a separating blank per line as well would
/// make `a\nb` read back as `a\n\nb`.
///
/// A value of nothing but whitespace is refused rather than written and read
/// back as `""`, because the reader cannot tell the two apart and the writer is
/// the half that knows which it was. The key is named, because a note that
/// cannot be written is a note the reader has to be told about.
fn write_value(
  b : StringBuilder,
  key : String,
  value : String,
) -> Result[Unit, String] {
  if value != "" && @tesseract.trim_ws(value) == "" {
    return Err(
      "the value of '" +
      @tesseract.trim_ws(key) +
      "' is only whitespace, which the markdown format would read back as empty",
    )
  }
  for line in @tesseract.split(value, "\n") {
    b.write_string(escape_body_line(strip_cr(line)))
    b.write_string("\n")
  }
  Ok(())
}

///|
/// Reads a document back.
///
/// `now` is the instant to stamp an entry with, because a notes entry carries no
/// time of its own. A document whose clock is manual carries its own instant and
/// that one wins — the same rule the checkpoint follows, for the same reason.
///
/// The refusals are the shape of the format, not accidents of this parser: no
/// front matter, an id this build does not know, a manual clock with no instant,
/// or no trailer. A malformed *entry* — a heading with no key — is skipped
/// instead, because one unreadable note among a hundred is not a reason to lose
/// the other ninety-nine. That is the same call `decode_entry` makes for a
/// checkpoint cell.
pub fn parse_markdown(
  text : String,
  now : Int64,
) -> Result[MarkdownDoc, String] {
  let raw = @tesseract.split(text, "\n")
  let lines : Array[String] = []
  for line in raw {
    lines.push(strip_cr(line))
  }
  // The front matter opens the file: a document that does not start with `---`
  // has no header, and a header is the one thing this format may not infer.
  let mut i = 0
  while i < lines.length() && is_blank(lines[i]) {
    i = i + 1
  }
  if i >= lines.length() || @tesseract.trim_ws(lines[i]) != "---" {
    return Err(
      "not a tesseract markdown document: it does not open with a front matter block",
    )
  }
  i = i + 1
  let mut id = ""
  let mut clock_name = ""
  // The instant is an **option**, not a number: `now: 0` is a real instant —
  // it is where a manual clock starts — and a reader that treated a zero as
  // "no instant given" would refuse a document that the writer had just
  // written. The two are different things, and only one of them is missing.
  let mut clock_now : Int64? = None
  let mut closed = false
  while i < lines.length() {
    let line = @tesseract.trim_ws(lines[i])
    if line == "---" {
      closed = true
      i = i + 1
      break
    }
    if line != "" {
      let at = match @tesseract.index_of_ci(line, ":") {
        None => return Err("a front matter line has no key: '" + line + "'")
        Some(n) => n
      }
      let key = @tesseract.trim_ws(@tesseract.slice(line, 0, at))
      let value = @tesseract.trim_ws(
        @tesseract.slice(line, at + 1, line.length()),
      )
      if key == "tesseract-memory" {
        id = value
      } else if key == "clock" {
        clock_name = value
      } else if key == "now" {
        // A millisecond instant does not fit an `Int32`, which is what the
        // core's own integer parser reads.
        clock_now = match parse_i64(value) {
          Some(n) => Some(n)
          None =>
            return Err("the front matter's 'now' is not a number: " + value)
        }
      }
    }
    i = i + 1
  }
  if !closed {
    return Err("the front matter is not closed by a second '---' line")
  }
  if id != "markdown-1" && id != MD_FORMAT_ID {
    return Err(
      "the document carries format '" +
      id +
      "' and this build reads 'markdown-1' and '" +
      MD_FORMAT_ID +
      "'",
    )
  }
  let manual = if clock_name == "manual" {
    true
  } else if clock_name == "system" {
    false
  } else {
    return Err(
      "the document names a clock this build does not know: '" +
      clock_name +
      "'",
    )
  }
  if manual && clock_now is None {
    return Err("the document says its clock is manual and gives no 'now'")
  }
  let stamp = if manual { clock_now.unwrap_or(now) } else { now }
  // The body. `scope` is the heading the entries below it sit under; an entry
  // that appears before any scope belongs to the default one, which is what a
  // hand-written file is most likely to mean.
  let entries : Array[@tesseract_memory.Entry] = []
  let mut scope = "default"
  let mut key = ""
  let mut body : Array[String] = []
  // The versions of the entry being read: what it said before, newest first.
  // A `#### was` heading starts one, and the lines under it are that
  // version's value rather than the entry's.
  let mut versions : Array[String] = []
  let mut version_body : Array[String] = []
  let mut in_version = false
  let mut seen_trailer = false
  while i < lines.length() {
    let line = lines[i]
    if line == MD_TRAILER {
      seen_trailer = true
      i = i + 1
      break
    }
    if @tesseract.starts_with(line, "#### ") {
      // A version ends where the next one starts.
      if in_version {
        versions.push(join_body(version_body))
        version_body = []
      }
      in_version = true
    } else if @tesseract.starts_with(line, "### ") {
      finish_entry(entries, scope, key, body, versions, stamp)
      key = @tesseract.trim_ws(@tesseract.slice(line, 4, line.length()))
      body = []
      versions = []
      version_body = []
      in_version = false
    } else if @tesseract.starts_with(line, "## ") {
      finish_entry(entries, scope, key, body, versions, stamp)
      key = ""
      body = []
      versions = []
      version_body = []
      in_version = false
      scope = @tesseract.trim_ws(@tesseract.slice(line, 3, line.length()))
    } else if in_version {
      version_body.push(unescape_body_line(line))
    } else {
      body.push(unescape_body_line(line))
    }
    i = i + 1
  }
  if in_version {
    versions.push(join_body(version_body))
  }
  finish_entry(entries, scope, key, body, versions, stamp)
  if !seen_trailer {
    return Err(
      "the document has no end marker, so it was truncated: " +
      MD_TRAILER +
      " is missing",
    )
  }
  // The document's own instant, or zero: a **manual** clock always has one by
  // now — the reader refused the document otherwise — and a system clock has
  // none, which is what the zero stands for.
  Ok({ clock_is_manual: manual, clock_now: clock_now.unwrap_or(0L), entries, })
}

///|
/// Adds the entry the reader was collecting, if it collected one.
///
/// A heading with nothing after it is skipped rather than stored under an empty
/// key: `###` with no text is not a key, and an entry under one could never be
/// found by the key it claims to have.
///
/// The **versions** go with the entry: they are what it said before, and a
/// document that carries them carries the entry's history with it.
fn finish_entry(
  entries : Array[@tesseract_memory.Entry],
  scope : String,
  key : String,
  body : Array[String],
  versions : Array[String],
  stamp : Int64,
) -> Unit {
  if key == "" {
    return
  }
  let pairs : Array[(String, String)] = []
  entries.push(
    @tesseract_memory.Entry::make(
      scope,
      key,
      join_body(body),
      stamp,
      0L,
      0L,
      false,
      stamp,
      0L,
      1.0,
      @tesseract_memory.new_metadata(pairs),
      false,
    ).with_versions(versions),
  )
}

///|
/// The body lines of one entry, as its value.
///
/// The blank lines at either end are the document's spacing, not the value's:
/// the writer puts one before each block and after each entry, so both are
/// dropped on the way back. Anything inside is kept exactly, which is what makes
/// a value with a paragraph break in it survive.
fn join_body(lines : Array[String]) -> String {
  let mut first = 0
  while first < lines.length() && is_blank(lines[first]) {
    first = first + 1
  }
  let mut last = lines.length() - 1
  while last >= first && is_blank(lines[last]) {
    last = last - 1
  }
  let b = StringBuilder::StringBuilder()
  let mut i = first
  let mut wrote = false
  while i <= last {
    if wrote {
      b.write_char('\n')
    }
    b.write_string(lines[i])
    wrote = true
    i = i + 1
  }
  b.to_string()
}

///|
/// Replaces what the store holds with what the document holds.
///
/// The store's clock is **not** moved: an entry carries absolute deadlines and
/// these carry none, so the clock this reads on decides nothing. The clock the
/// document names is reported by `parse_markdown` and applied by whoever built
/// the store — which is the same division the checkpoint format uses.
///
/// Nothing is replaced until the whole document has parsed. A reload that
/// emptied the store and then failed would leave the caller with nothing and an
/// error, and those two together are worse than either of them.
pub fn load_markdown_into(
  memory : @tesseract_memory.Memory,
  text : String,
) -> Result[Int32, String] {
  let doc = match parse_markdown(text, memory.clock().read()) {
    Ok(d) => d
    Err(message) => return Err(message)
  }
  @tesseract_memory.Memory::clear(memory)
  for entry in doc.entries {
    ignore(memory.restore_entry(entry))
  }
  Ok(doc.entries.length())
}
