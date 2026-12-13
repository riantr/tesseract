///|
/// The version ring: what a key said before.
///
/// A version is the text an entry held before the text it holds now. The ring
/// is a **window**, not a history: it holds a fixed number of versions, and
/// the oldest one goes when it does not fit.
///
/// The ring is history and not content. A version is not live, it is not
/// found by a search, it is not counted against the byte budget, and it can
/// never cost a live entry its room — a note that has been superseded must
/// not be able to throw away a note that is still there.
///
/// The clock is manual in every test, so each of these is a number rather
/// than a race.

///|
/// A memory on a clock the test moves by hand.
fn versions_memory() -> @tesseract_memory.Memory {
  @tesseract_memory.new_memory_with_clock(
    @tesseract_memory.default_config().with_capacity(10),
    @tesseract_memory.memory_clock_manual(0L),
  )
}

///|
/// A memory with a byte budget, on a clock the test moves by hand.
fn versions_memory_with_budget(max_bytes : Int64) -> @tesseract_memory.Memory {
  @tesseract_memory.new_memory_with_clock(
    @tesseract_memory.default_config()
    .with_capacity(10)
    .with_max_bytes(max_bytes),
    @tesseract_memory.memory_clock_manual(0L),
  )
}

///|
/// A write that changes the value keeps the old one.
///
/// This is the whole of it: the text that was there before is still there, and
/// it is there as a **version** — the newest one first.
test "a write that changes the value keeps the old one" {
  let m = versions_memory()
  assert_true(m.put("k", "first"))
  assert_true(m.put("k", "second"))
  assert_eq(m.get("k"), Some("second"))
  assert_eq(m.versions_of("k"), ["first"])
}

///|
/// A write that puts the same value back is not a new version.
///
/// The value did not change, so there is nothing to remember: a ring full of
/// copies of one value would answer no question, and it would cost the room
/// the live content needs.
test "a write that puts the same value back is not a new version" {
  let m = versions_memory()
  assert_true(m.put("k", "same"))
  assert_true(m.put("k", "same"))
  assert_true(m.put("k", "same"))
  assert_eq(m.versions_of("k"), [])
  assert_eq(m.get("k"), Some("same"))
}

///|
/// The ring is a window, and the oldest version goes when it does not fit.
///
/// The depth is a promise about the size of the ring, so it is checked
/// against the constant the package publishes rather than against a number
/// written down here.
test "the ring is a window, and the oldest version goes" {
  let m = versions_memory()
  let mut i = 0
  while i <= @tesseract_memory.VERSION_RING_DEPTH + 1 {
    assert_true(m.put("k", "v" + i.to_string()))
    i = i + 1
  }
  let versions = m.versions_of("k")
  assert_eq(versions.length(), @tesseract_memory.VERSION_RING_DEPTH)
  // The newest version is the one that was there before the last write.
  assert_eq(versions[0], "v" + @tesseract_memory.VERSION_RING_DEPTH.to_string())
}

///|
/// Only the current version is alive.
///
/// A version is not an entry: it is not counted, it is not found by a search,
/// and it does not make the store any bigger. The store still holds one entry
/// for the key, whatever the entry has said before.
test "only the current version is alive" {
  let m = versions_memory()
  assert_true(m.put("k", "current"))
  assert_true(m.put("k", "older"))
  assert_eq(m.size(), 1)
  assert_eq(m.keys(), ["k"])
  assert_eq(m.entries().length(), 1)
  // A search finds the value the entry holds now, and not the one it held
  // before.
  assert_eq(m.search("older", 10).length(), 1)
  assert_eq(m.search("current", 10).length(), 0)
}

///|
/// The versions are not counted against the byte budget.
///
/// The budget is about what the memory holds **alive**, and a version is not
/// alive. So a store whose budget is exactly the size of its live content can
/// still write a new value over an old one — the superseded value does not
/// cost the live one its room.
test "the versions are not counted against the byte budget" {
  // A budget of six bytes: the live value is six bytes and the version would
  // be another six.
  let m = versions_memory_with_budget(6L)
  assert_true(m.put("k", "aaaaaa"))
  assert_true(m.put("k", "bbbbbb"))
  assert_eq(m.get("k"), Some("bbbbbb"))
  assert_eq(m.versions_of("k"), ["aaaaaa"])
  // The budget still says what it says: six bytes of live content.
  assert_eq(m.size_bytes(), 6L)
}

///|
/// A key that is gone has no versions.
///
/// The ring belongs to the entry, so a forgotten key takes its history with
/// it — and a key written again starts a fresh ring rather than inheriting
/// one.
test "a key that is gone has no versions" {
  let m = versions_memory()
  assert_true(m.put("k", "first"))
  assert_true(m.put("k", "second"))
  assert_true(m.delete("k"))
  assert_eq(m.versions_of("k"), [])
  assert_true(m.put("k", "third"))
  assert_eq(m.versions_of("k"), [])
}
