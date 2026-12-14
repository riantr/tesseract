///|
/// The durable memory: what it keeps, what it brings back, and what it refuses.
///
/// The fixture writes a real file. The whole job of this package is crossing
/// the process boundary, so a test that kept the store in memory would not be
/// testing the thing that can break.
///
/// The clock is a **manual** one throughout, because a test that reads the
/// host clock cannot assert that something has not happened yet — and the
/// rules this file pins are all about time.
fn scratch(name : String) -> String {
  "tesseract_memory_db_test_" + name + ".db"
}

///|
/// Removes the file a test used. Removing a file that was never created is
/// the normal case here, not a failure worth reporting.
fn remove(path : String) -> Unit {
  @xfs.remove_file(path) catch {
    _ => ()
  }
}

///|
/// A store with a capacity and nothing else.
fn config(capacity : Int32) -> @tesseract_memory.Config {
  @tesseract_memory.default_config().with_capacity(capacity)
}

///|
/// Opens a durable memory on a manual clock that starts at `now`.
fn open_at(
  path : String,
  capacity : Int32,
  now : Int64,
) -> @tesseract_memory_db.DurableMemory {
  @tesseract_memory_db.open_with_clock(
    path,
    config(capacity),
    @tesseract_memory.memory_clock_manual(now),
  ).unwrap()
}

///|
/// Whether an open was refused.
fn refused(result : Result[@tesseract_memory_db.DurableMemory, String]) -> Bool {
  match result {
    Ok(_) => false
    Err(_) => true
  }
}

///|
/// The keys the file holds, read straight out of it.
///
/// The file is the checkpoint, and "the file holds the live entries" is a
/// claim about the **file** — not only about what a reload of it produces.
/// A reload that drops an expired entry on the way in would give the same
/// answer as a checkpoint that never wrote it, and only the file itself tells
/// the two apart.
fn file_keys(path : String) -> Array[String] raise {
  let conn = @sqlite3.Connection::open(path)
  defer conn.close()
  let stmt = conn.prepare("SELECT key FROM sudoku_cells ORDER BY grid_position")
  defer stmt.finalize()
  let out : Array[String] = []
  while stmt.step() {
    let key : String = stmt.column(index=0)
    out.push(key)
  }
  out
}

///|
/// A reload brings back exactly the entries that were live.
///
/// The clock is moved **without** a checkpoint, so the file on disk still
/// holds the entry that is about to die. The checkpoint is what has to
/// notice, and the reload is what has to leave it out.
test "a reload brings back exactly the entries that were live" {
  let path = scratch("live")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(
    d.put_with_ttl("short", "a", @tesseract_memory.ttl_absolute(1000L)).unwrap(),
  )
  ignore(
    d
    .put_with_ttl("long", "b", @tesseract_memory.ttl_absolute(100000L))
    .unwrap(),
  )
  ignore(d.put("forever", "c").unwrap())
  ignore(d.memory().advance(2000L))
  ignore(d.checkpoint().unwrap())
  // The file itself holds the live set: the header, and the two entries that
  // are still alive. The one whose time was up is not in it.
  let keys = file_keys(path)
  assert_eq(keys.length(), 3)
  assert_eq(keys[0], "tesseract-memory")
  assert_eq(keys[1], "forever")
  assert_eq(keys[2], "long")
  let again = open_at(path, 10, 0L)
  assert_eq(again.get("short"), None)
  assert_eq(again.get("long"), Some("b"))
  assert_eq(again.get("forever"), Some("c"))
  assert_eq(again.size(), 2)
  remove(path)
}

///|
/// The deadline is absolute, not a lifetime.
///
/// A lifetime is measured from the moment of the write, so a checkpoint that
/// stored one would move every deadline forward by however long the store was
/// closed. The entry below was written at t=500 with a lifetime of 1000ms, so
/// its deadline is 1500 and its lifetime is 1000 — and the two are different
/// numbers on purpose. A checkpoint that stored the lifetime would bring back
/// a deadline of 1000, and one that recomputed the deadline from the clock
/// would bring back 2000. The entry had 500ms left when it was written out,
/// and it must have 500ms left when it comes back.
test "the deadline is absolute, not a lifetime" {
  let path = scratch("absolute")
  remove(path)
  let d = open_at(path, 10, 500L)
  ignore(
    d.put_with_ttl("k", "v", @tesseract_memory.ttl_absolute(1000L)).unwrap(),
  )
  ignore(d.memory().advance(500L))
  ignore(d.checkpoint().unwrap())
  let again = open_at(path, 10, 0L)
  let entry = again.entry("k").unwrap()
  assert_eq(entry.window_ms(), 1000L)
  assert_eq(entry.deadline(), 1500L)
  assert_eq(again.memory().now(), 1000L)
  assert_eq(entry.deadline() - again.memory().now(), 500L)
  remove(path)
}

///|
/// The clock comes back with the entries.
///
/// A store on a manual clock that was reopened on a fresh one would find its
/// entries younger than they were, and the age it reports would be negative.
test "the clock comes back with the entries" {
  let path = scratch("clock")
  remove(path)
  let d = open_at(path, 10, 12345L)
  ignore(d.put("k", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  let again = open_at(path, 10, 0L)
  assert_eq(again.memory().now(), 12345L)
  remove(path)
}

///|
/// A refused write leaves the store unchanged.
///
/// The store is full of pinned entries, so there is no room for the new one.
/// The refusal has to leave the store as it was **and** the file as it was: a
/// refused write that wrote the file would have written a different store.
test "a refused write leaves the store unchanged" {
  let path = scratch("refused")
  remove(path)
  let d = open_at(path, 1, 0L)
  ignore(
    d
    .put_spec("keep", "v", @tesseract_memory.default_spec().with_pinned(true))
    .unwrap(),
  )
  assert_eq(d.put("other", "v").unwrap(), false)
  assert_eq(d.get("keep"), Some("v"))
  assert_eq(d.get("other"), None)
  assert_eq(d.size(), 1)
  // And the file is the same store.
  let again = open_at(path, 1, 0L)
  assert_eq(again.get("keep"), Some("v"))
  assert_eq(again.get("other"), None)
  assert_eq(again.size(), 1)
  remove(path)
}

///|
/// The labels, the importance and the pin survive a reload.
test "the labels, the importance and the pin survive a reload" {
  let path = scratch("state")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(
    d
    .put_spec(
      "k",
      "v",
      @tesseract_memory.default_spec()
      .with_importance(0.5)
      .with_metadata(@tesseract_memory.new_metadata([("kind", "task")]))
      .with_pinned(true),
    )
    .unwrap(),
  )
  let again = open_at(path, 10, 0L)
  let entry = again.entry("k").unwrap()
  assert_eq(entry.importance(), 0.5)
  assert_eq(entry.pinned(), true)
  assert_eq(entry.metadata().has_value("kind", "task"), true)
  remove(path)
}

///|
/// The scopes survive a reload, and a scope's key is not the default scope's.
test "the scopes survive a reload" {
  let path = scratch("scopes")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.scope("work").put("todo", "ship").unwrap())
  ignore(d.put("todo", "buy milk").unwrap())
  let again = open_at(path, 10, 0L)
  assert_eq(again.scope("work").get("todo"), Some("ship"))
  assert_eq(again.get("todo"), Some("buy milk"))
  assert_eq(again.scopes().length(), 2)
  remove(path)
}

///|
/// The hit count survives a reload, so the ranking survives it too.
///
/// The count is what the LFU policy ranks by, so a store that came back with
/// its counters at zero would be a store that forgot which entries it had
/// been asked for.
test "the hit count survives a reload, so the ranking survives it too" {
  let path = scratch("hits")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.put("k", "v").unwrap())
  ignore(d.get("k"))
  ignore(d.get("k"))
  ignore(d.checkpoint().unwrap())
  let again = open_at(path, 10, 0L)
  assert_eq(again.entry("k").unwrap().hits(), 2L)
  remove(path)
}

///|
/// A file that is not there yet starts empty.
test "a file that is not there yet starts empty" {
  let path = scratch("new")
  remove(path)
  let d = open_at(path, 10, 0L)
  assert_eq(d.size(), 0)
  assert_eq(d.keys().length(), 0)
  remove(path)
}

///|
/// A checkpoint that does not fit the store it is opened with is refused.
///
/// It is refused rather than half-loaded: restoring an entry into a store
/// that is already full evicts the entries that were there, so a store
/// opened with too small a capacity would lose what the file held.
test "a checkpoint that does not fit the store it is opened with is refused" {
  let path = scratch("toobig")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.put("a", "1").unwrap())
  ignore(d.put("b", "2").unwrap())
  ignore(d.checkpoint().unwrap())
  assert_true(refused(@tesseract_memory_db.open(path, config(1))))
  remove(path)
}

///|
/// The ceiling is the largest checkpoint lattice, not the smallest one.
///
/// It used to be 255 — a side-4 lattice's worth — so a capacity of a thousand
/// was refused before the file was even opened. That made the tier unusable for
/// the thing it is for: one static-analysis pass files 150 entries and one
/// doubleML run files 219 before run metadata, VCs or history, and a store that
/// cannot be opened with room for them is not a store to persist them in.
test "a capacity larger than a small checkpoint lattice is accepted" {
  let path = scratch("big")
  remove(path)
  assert_eq(@tesseract_memory_db.max_entries(), 9999)
  let d = open_at(path, 5000, 0L)
  assert_eq(d.memory().capacity(), 5000)
  remove(path)
}

///|
/// A capacity above the largest lattice is refused, and the refusal names the
/// real ceiling.
///
/// The rule itself is unchanged and still right: a store whose capacity exceeds
/// what a checkpoint can hold could not be reopened. Only the number moved.
test "a capacity above the largest checkpoint lattice is refused" {
  let path = scratch("toobigcapacity")
  remove(path)
  let result = @tesseract_memory_db.open(path, config(10000))
  assert_true(refused(result))
  assert_true(
    match result {
      Err(message) => message.contains("9999")
      Ok(_) => false
    },
  )
  remove(path)
}

///|
/// A thousand entries round trip.
///
/// This is the case the tier was reported unable to serve: a store opened with
/// capacity 5000 and asked to hold a thousand entries. It could not be opened at
/// all — the capacity was refused before the file was touched — because a side-4
/// lattice holds 255.
///
/// The side is chosen from how many entries are live and **recorded in the
/// file**, so the reader builds the lattice the file was written on. Without
/// that record a reader would build a side-4 lattice, refuse every row above
/// position 256, and come back with a store quietly missing its tail.
///
/// The writes go through the handle and are checkpointed once: a checkpoint
/// re-serialises the whole store, so a thousand checkpoints of a thousand
/// entries would measure the file rather than this rule.
test "a thousand entries round trip" {
  let path = scratch("grow")
  remove(path)
  let d = open_at(path, 5000, 0L)
  let handle = d.memory()
  let mut i = 0
  while i < 1000 {
    ignore(handle.put("k" + i.to_string(), "v" + i.to_string()))
    i = i + 1
  }
  assert_eq(d.size(), 1000)
  ignore(d.checkpoint().unwrap())
  // 1000 entries and the header need more than the 625 cells side 5 has, and
  // no more than the 1296 side 6 has.
  assert_eq(@tesseract_sqlite.saved_side(path), Some(6L))
  let again = open_at(path, 5000, 0L)
  assert_eq(again.size(), 1000)
  assert_eq(again.get("k0"), Some("v0"))
  assert_eq(again.get("k999"), Some("v999"))
  remove(path)
}

///|
/// The lattice grows at exactly the entry the old one could not hold, and not
/// before.
///
/// Growth is by need rather than always to the maximum: the store is one flat
/// array of `side^4` cells, so a store of a hundred entries on a side-10 lattice
/// would allocate ten thousand cells to write a hundred and one. The floor also
/// matters for a different reason — a side-4 file is what every build before
/// this one reads, so a small store must keep writing one.
test "the checkpoint lattice grows at the entry the old one could not hold" {
  let path = scratch("boundary")
  remove(path)
  let d = open_at(path, 5000, 0L)
  let handle = d.memory()
  let mut i = 0
  while i < 255 {
    ignore(handle.put("k" + i.to_string(), "v"))
    i = i + 1
  }
  ignore(d.checkpoint().unwrap())
  assert_eq(@tesseract_sqlite.saved_side(path), Some(4L))
  // The 256th entry is one past what a side-4 lattice holds: 255 entries and
  // the header fill it exactly.
  ignore(d.put("one-more", "v").unwrap())
  assert_eq(@tesseract_sqlite.saved_side(path), Some(5L))
  assert_eq(d.size(), 256)
  let again = open_at(path, 5000, 0L)
  assert_eq(again.size(), 256)
  assert_eq(again.get("one-more"), Some("v"))
  remove(path)
}

///|
/// A checkpoint that records no side is read as the side-4 file it is.
///
/// Every checkpoint written before 0.1.17 carries no side — the row was added
/// with that release — and every one of those is a side-4 lattice. So the reader
/// falls back to four rather than refusing the file: the alternative would strand
/// every memory a caller already has on disk, which is the one thing a format
/// change must not do.
test "a checkpoint that records no side is read as a side-4 file" {
  let path = scratch("noside")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.put("k", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  drop_meta(path, "side")
  assert_eq(@tesseract_sqlite.saved_side(path), None)
  let again = open_at(path, 10, 0L)
  assert_eq(again.get("k"), Some("v"))
  assert_eq(again.size(), 1)
  remove(path)
}

///|
/// A file whose cells do not fit the lattice it says it was written on is
/// refused, not half-read.
///
/// The reader sizes its lattice from the side the file records, so a row above
/// that lattice's last position means the file disagrees with itself — a
/// hand-edited file, or one written by something that got the side wrong. The
/// store refuses such rows one at a time; a reader that dropped the count would
/// report "loaded 256" as a success and hand back a store quietly missing its
/// tail.
test "a checkpoint whose cells do not fit its own side is refused" {
  let path = scratch("truncated")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.put("k", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  assert_eq(@tesseract_sqlite.saved_side(path), Some(4L))
  let conn = @sqlite3.Connection::open(path)
  let stmt = conn.prepare(
    "INSERT INTO sudoku_cells (grid_position, key, value, digit, timestamp) VALUES (300, ?, ?, 0, ?)",
  )
  stmt.bind(index=1, "ghost")
  stmt.bind(index=2, "{}")
  stmt.bind(index=3, "1")
  ignore(stmt.step())
  stmt.finalize()
  conn.close()
  assert_true(refused(@tesseract_memory_db.open(path, config(10))))
  remove(path)
}

///|
/// A checkpoint written on a lattice larger than this build reads is refused by
/// name, rather than read for the part that fits.
///
/// This is the guarantee the recorded side buys, and it is the honest one: a
/// checkpoint is readable by any build whose maximum side is at least its own.
/// The alternative — a fixed side for everybody — is what capped the tier at
/// 255 in the first place.
test "a checkpoint written on a lattice this build cannot address is refused" {
  let path = scratch("futureside")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.put("k", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  let conn = @sqlite3.Connection::open(path)
  let stmt = conn.prepare(
    "UPDATE sudoku_meta SET value = '11' WHERE name = 'side'",
  )
  ignore(stmt.step())
  stmt.finalize()
  conn.close()
  let result = @tesseract_memory_db.open(path, config(10))
  assert_true(refused(result))
  assert_true(
    match result {
      Err(message) => message.contains("side 11")
      Ok(_) => false
    },
  )
  remove(path)
}

///|
/// A store working in a branch is not written to the file.
///
/// The file carries **one** environment. A branch written into it would come
/// back as a plain set of entries with the edge to its parent lost, so the
/// write is refused while the branch is still whole — and the refusal says
/// which branch it was and what to do about it, rather than just failing.
test "a store working in a branch is not written to the file" {
  let path = scratch("branch")
  remove(path)
  let d = open_at(path, 10, 0L)
  let handle = d.memory()
  ignore(d.put("keep", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  // The store's handle is the store, so the branch is the store's branch.
  assert_true(handle.fork("feature"))
  assert_true(handle.switch_branch("feature"))
  ignore(handle.put("only-here", "w"))
  let result = d.checkpoint()
  assert_true(
    match result {
      Err(_) => true
      Ok(_) => false
    },
  )
  assert_true(
    match result {
      Err(message) => message.contains("feature") && message.contains("main")
      Ok(_) => false
    },
  )
  // And the file still holds the root's entries, not the branch's.
  let again = open_at(path, 10, 0L)
  assert_eq(again.get("keep"), Some("v"))
  assert_eq(again.get("only-here"), None)
  remove(path)
}

///|
/// A scope of a store working in a branch is refused **before** it writes.
///
/// The scope writes through the same store, so it is the same refusal — and
/// it comes first: a scope that changed the memory and then failed to write
/// would leave the two out of step, and the next successful write would put
/// the difference in the file. A refused write leaves the memory as it was.
test "a scope of a store working in a branch is refused before it writes" {
  let path = scratch("scopebranch")
  remove(path)
  let d = open_at(path, 10, 0L)
  let handle = d.memory()
  ignore(d.put("keep", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  assert_true(handle.fork("feature"))
  assert_true(handle.switch_branch("feature"))
  let result = d.scope("work").put("only-here", "w")
  assert_true(
    match result {
      Err(_) => true
      Ok(_) => false
    },
  )
  // The memory was not changed either: the branch still holds what it held.
  assert_eq(handle.scope("work").get("only-here"), None)
  assert_eq(handle.get("only-here"), None)
  remove(path)
}

///|
/// A store working in a branch is not reloaded either.
///
/// The file holds the root's environment, so a reload would put the root's
/// entries into the branch and call them the branch's — the same loss as
/// writing the branch into the file, and refused for the same reason.
test "a store working in a branch is not reloaded either" {
  let path = scratch("reloadbranch")
  remove(path)
  let d = open_at(path, 10, 0L)
  let handle = d.memory()
  ignore(d.put("keep", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  assert_true(handle.fork("feature"))
  assert_true(handle.switch_branch("feature"))
  let result = d.reload()
  assert_true(
    match result {
      Err(_) => true
      Ok(_) => false
    },
  )
  remove(path)
}

///|
/// A scope that clears itself writes the store in its **own** format.
///
/// A markdown store's file is a document, and a scope that cleared itself into
/// a checkpoint would leave a file the store could no longer read — and the
/// scope would be gone, so nothing could put it back. The check is that the
/// file still **opens**: a file of the wrong format is not a file the store
/// can read, whatever the bytes in it are.
///
/// The entry is written through the **memory** rather than through the store,
/// so the file is written for the first time by the scope's clear. A file that
/// already held a document would make the wrong writer fail on the way in
/// rather than on the way out, and the rule is about what the scope's clear
/// leaves behind.
test "a scope that clears itself writes the store in its own format" {
  let path = scratch("clearformat")
  remove(path)
  let d = @tesseract_memory_db.open_with_format(
    path,
    config(10),
    @tesseract_memory.memory_clock_manual(0L),
    @tesseract_memory_db.Markdown,
  ).unwrap()
  ignore(d.memory().put("keep", "v"))
  ignore(d.memory().scope("work").put("gone", "w"))
  ignore(d.scope("work").clear().unwrap())
  // The file is still a document the store can read back.
  let again = @tesseract_memory_db.open_with_format(
    path,
    config(10),
    @tesseract_memory.memory_clock_manual(0L),
    @tesseract_memory_db.Markdown,
  )
  assert_true(
    match again {
      Ok(_) => true
      Err(_) => false
    },
  )
  match again {
    Err(_) => ()
    Ok(store) => {
      assert_eq(store.get("keep"), Some("v"))
      assert_eq(store.get("gone"), None)
    }
  }
  remove(path)
}

///|
/// The handle the store hands out is the store itself.
///
/// `DurableMemory::memory` returns the memory **by value**, and a value that
/// comes back by value could be a copy: a copy would have its own clock, its
/// own byte total and its own entry map, and the checkpoint would then be
/// written from a different store than the one the caller wrote to. The store
/// and the file are the same store, so the handle has to be the same store too.
test "the handle the store hands out is the store itself" {
  let path = scratch("handle")
  remove(path)
  let d = open_at(path, 10, 0L)
  let handle = d.memory()
  ignore(handle.put("k", "v"))
  // The write through the handle is in the store the checkpoint reads.
  assert_eq(d.size(), 1)
  assert_eq(d.get("k"), Some("v"))
  // And the clock moved through the handle is the clock the checkpoint writes.
  ignore(handle.advance(5000L))
  assert_eq(d.memory().now(), 5000L)
  ignore(d.checkpoint().unwrap())
  let again = open_at(path, 10, 0L)
  assert_eq(again.memory().now(), 5000L)
  assert_eq(again.get("k"), Some("v"))
  remove(path)
}

///|
/// A checkpoint on the host's clock does not override the clock it is opened
/// with.
///
/// A **manual** clock in the checkpoint wins, because the entries in it were
/// written on that timeline. The **system** clock is not a timeline at all —
/// it is the host's clock, and it says nothing about when anything was
/// written — so a checkpoint that carries it must not turn a manual clock
/// into the host's.
test "a checkpoint on the host's clock does not override the clock it is opened with" {
  let path = scratch("system")
  remove(path)
  let on_host = @tesseract_memory_db.open(path, config(10)).unwrap()
  ignore(on_host.put("k", "v").unwrap())
  let manual = @tesseract_memory_db.open_with_clock(
    path,
    config(10),
    @tesseract_memory.memory_clock_manual(0L),
  ).unwrap()
  assert_eq(manual.memory().clock().is_manual(), true)
  remove(path)
}

///|
/// A reload keeps the store's clock, and what that clock puts in the past
/// does not come back.
///
/// The clock moves here without a checkpoint, so the file still holds both
/// entries. The reload takes the file's entries, but the clock is the
/// store's — and the entry whose deadline the store's clock puts in the past
/// is dead, so it does not come back.
test "a reload keeps the store's clock, and what that clock puts in the past does not come back" {
  let path = scratch("reloadclock")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(
    d.put_with_ttl("short", "a", @tesseract_memory.ttl_absolute(1000L)).unwrap(),
  )
  ignore(
    d
    .put_with_ttl("long", "b", @tesseract_memory.ttl_absolute(100000L))
    .unwrap(),
  )
  ignore(d.memory().advance(2000L))
  ignore(d.reload().unwrap())
  // The clock is where it was left, not where the file says it was.
  assert_eq(d.memory().now(), 2000L)
  assert_eq(d.get("short"), None)
  assert_eq(d.get("long"), Some("b"))
  assert_eq(d.size(), 1)
  remove(path)
}

///|
/// A reload does not take in an entry that is already dead.
///
/// The store's room is one entry wide, and the file holds two: the live one
/// and the one whose time was up before the clock moved. The entries are
/// restored in **key order**, so the live one is taken in first — and then
/// there is no room for the dead one.
///
/// A restore that took the dead one in would have to make room for it, and the
/// room would come out of the live one: a dead entry evicting a live one is
/// the store losing something to something that is not there. So the dead one
/// is refused, and the live one keeps its place.
///
/// The store's own sweep would drop the dead entry at the next observation
/// anyway, so the difference is not in what the store holds at the end. It is
/// in what it had to throw away to get there.
test "a reload does not take in an entry that is already dead" {
  let path = scratch("dead")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(
    d
    .put_with_ttl("a-live", "bbbb", @tesseract_memory.ttl_absolute(100000L))
    .unwrap(),
  )
  ignore(
    d
    .put_with_ttl("b-dead", "aaaa", @tesseract_memory.ttl_absolute(1000L))
    .unwrap(),
  )
  // The room goes down to one entry.
  ignore(d.set_config(config(1)).unwrap())
  // The clock moves past the dead entry's deadline, without a checkpoint, so
  // the file still holds both of them.
  ignore(d.memory().advance(2000L))
  ignore(d.reload().unwrap())
  // The live entry is still there.
  assert_eq(d.get("a-live"), Some("bbbb"))
  assert_eq(d.get("b-dead"), None)
  assert_eq(d.size(), 1)
  remove(path)
}

///|
/// The kind of an entry survives a reload, because the kind is a label.
///
/// The kind is not a field of its own — it is the value of the `kind` label —
/// so the checkpoint has nothing extra to store and nothing extra to restore.
/// The kind comes back because the labels do, and the labels come back because
/// they are part of the entry.
test "the kind of an entry survives a reload, because the kind is a label" {
  let path = scratch("kind")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(
    d
    .put_spec(
      "todo",
      "ship it",
      @tesseract_memory.default_spec().with_metadata(
        @tesseract_memory.no_metadata().with_kind("task"),
      ),
    )
    .unwrap(),
  )
  let again = open_at(path, 10, 0L)
  assert_eq(again.entry("todo").unwrap().kind(), Some("task"))
  assert_eq(again.memory().kinds().length(), 1)
  assert_eq(again.memory().kinds()[0].0, "task")
  assert_eq(again.memory().kinds()[0].1, 1)
  remove(path)
}

///|
/// A reload replaces what the store holds with what the file holds.
test "a reload replaces what the store holds with what the file holds" {
  let path = scratch("reload")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.put("k", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  // A write through the raw store is **not** checkpointed, so the store and
  // the file have drifted apart. That is what the reload undoes.
  ignore(d.memory().put("extra", "w"))
  assert_eq(d.size(), 2)
  ignore(d.reload().unwrap())
  assert_eq(d.size(), 1)
  assert_eq(d.get("k"), Some("v"))
  assert_eq(d.get("extra"), None)
  remove(path)
}

///|
/// Whether a reload was refused.
fn reload_refused(result : Result[Int32, String]) -> Bool {
  match result {
    Ok(_) => false
    Err(_) => true
  }
}

///|
/// Rewrites the header cell of a checkpoint file.
///
/// The header is the cell at position 1: `key` is the name it is filed under
/// and `value` is the JSON that carries the format version. A test that
/// rewrites it is presenting the reader with a file it was not written to
/// understand.
fn rewrite_header(path : String, key : String, value : String) -> Unit raise {
  let conn = @sqlite3.Connection::open(path)
  defer conn.close()
  let stmt = conn.prepare(
    "UPDATE sudoku_cells SET key = ?, value = ? WHERE grid_position = 1",
  )
  defer stmt.finalize()
  stmt.bind(index=1, key)
  stmt.bind(index=2, value)
  ignore(stmt.step())
}

///|
/// Removes the header cell of a checkpoint file.
///
/// The entries stay where they are, so the file still holds a store's worth
/// of data — it just no longer says what format it is in.
fn drop_header(path : String) -> Unit raise {
  let conn = @sqlite3.Connection::open(path)
  defer conn.close()
  let stmt = conn.prepare("DELETE FROM sudoku_cells WHERE grid_position = 1")
  defer stmt.finalize()
  ignore(stmt.step())
}

///|
/// Removes one row of the file's meta table, as a file written before that row
/// existed would be missing it.
fn drop_meta(path : String, name : String) -> Unit raise {
  let conn = @sqlite3.Connection::open(path)
  defer conn.close()
  let stmt = conn.prepare("DELETE FROM sudoku_meta WHERE name = ?")
  defer stmt.finalize()
  stmt.bind(index=1, name)
  ignore(stmt.step())
}

///|
/// A checkpoint that carries a format version this build does not know is
/// refused, not half-read.
///
/// `FORMAT_VERSION` promises it: "a checkpoint that carries a version this
/// build does not know is refused rather than half-read". It used to be read
/// anyway, and the store came back on the caller's clock — so every entry
/// the file's own clock had already expired was gone, and nothing said so.
test "a checkpoint with a format version this build does not know is refused" {
  let path = scratch("version")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.put("k", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  rewrite_header(
    path, "tesseract-memory", "{\"format\":\"2\",\"clock\":\"manual\",\"now\":\"0\"}",
  )
  let result = @tesseract_memory_db.open_with_clock(
    path,
    config(10),
    @tesseract_memory.memory_clock_manual(0L),
  )
  assert_eq(refused(result), true)
  remove(path)
}

///|
/// A file whose first cell is not this format's header is refused.
///
/// Any SQLite file with the right tables in it would otherwise be taken for
/// a checkpoint, and read as one.
test "a file whose first cell is not this format's header is refused" {
  let path = scratch("header-key")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.put("k", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  rewrite_header(path, "some-other-tool", "{\"format\":\"1\"}")
  let result = @tesseract_memory_db.open_with_clock(
    path,
    config(10),
    @tesseract_memory.memory_clock_manual(0L),
  )
  assert_eq(refused(result), true)
  remove(path)
}

///|
/// A checkpoint with no header cell at all is refused.
///
/// The header is what says what the file is; a file with no header is a file
/// this build cannot make sense of.
test "a checkpoint with no header cell at all is refused" {
  let path = scratch("no-header")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.put("k", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  drop_header(path)
  let result = @tesseract_memory_db.open_with_clock(
    path,
    config(10),
    @tesseract_memory.memory_clock_manual(0L),
  )
  assert_eq(refused(result), true)
  remove(path)
}

///|
/// A reload of a checkpoint this build cannot read is refused, and the store
/// keeps what it held.
///
/// A reload empties the store before it fills it, so a refusal that came
/// after the emptying would leave the caller with nothing and an error — and
/// those two together are worse than either of them.
test "a reload of a checkpoint this build cannot read is refused, and the store keeps what it held" {
  let path = scratch("reload-version")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.put("k", "v").unwrap())
  ignore(d.checkpoint().unwrap())
  rewrite_header(
    path, "tesseract-memory", "{\"format\":\"2\",\"clock\":\"manual\",\"now\":\"0\"}",
  )
  assert_eq(reload_refused(d.reload()), true)
  assert_eq(d.get("k"), Some("v"))
  remove(path)
}

///|
/// The checkpoint is a core lattice, and the adapter reads it back.
///
/// The durable store writes its checkpoint in the core's own format: a lattice
/// of cells, in the file the `.db` adapter reads and writes. So the file can
/// be read without the memory tier at all — by the core, through the adapter
/// — and the entry comes back out of it.
///
/// A test that read the file back with the store would pass even if the two
/// packages had stopped agreeing about the format, because each would be
/// talking to itself. This one reads the file with the other two.
test "the checkpoint is a core lattice the adapter can read back" {
  let path = scratch("core-lattice")
  remove(path)
  let d = open_at(path, 10, 0L)
  ignore(d.put("a", "hello").unwrap())
  ignore(d.checkpoint().unwrap())
  // Read the file back with the adapter and the core, with no memory tier in
  // sight. The checkpoint's own lattice is four cells per axis, so the
  // reading one has to be at least that big.
  let lat = @tesseract.new_db(
    "tesseract",
    @tesseract.lattice_of(4L).unwrap(),
    @tesseract.new_logger("test"),
  )
  let report = @tesseract_sqlite.load(path, lat)
  // The header is the first cell and the entry is the second, and the
  // adapter put both back where they were.
  assert_eq(report.loaded, 2)
  assert_eq(report.rejected, 0)
  let header = @tesseract.Tesseract::cell_at(lat, 1L).unwrap()
  assert_true(header.key != "")
  let cell = @tesseract.Tesseract::cell_at(lat, 2L).unwrap()
  assert_eq(cell.key, "a")
  remove(path)
}

///|
/// A checkpoint does not carry the versions, and a notes document does.
///
/// The checkpoint is swept to the live set, and a history is not live — so the
/// versions of a checkpoint store are in memory and not in the file, and a
/// reload brings back the live set alone. The notes format is the one whose
/// purpose a history serves, so it carries them.
test "a checkpoint does not carry the versions, and a notes document does" {
  let db = scratch("no-versions")
  remove(db)
  let store = open_at(db, 10, 100L)
  match store.put("k", "first") {
    Ok(_) => ()
    Err(message) => abort("the first write failed: " + message)
  }
  match store.put("k", "second") {
    Ok(_) => ()
    Err(message) => abort("the second write failed: " + message)
  }
  // The versions are in memory.
  assert_eq(store.versions_of("k"), ["first"])
  // And they are not in the file: a reload brings back the live set.
  match store.reload() {
    Ok(_) => ()
    Err(message) => abort("the reload failed: " + message)
  }
  assert_eq(store.versions_of("k"), [])
  assert_eq(store.get("k"), Some("second"))
  remove(db)
}
