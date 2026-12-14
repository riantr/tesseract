///|
/// The branches of a memory: parent edges, and an environment of their own.
///
/// A branch is a line of the memory's development. It has a **parent edge** —
/// the line it was forked from — and an **environment**: the entries it holds
/// and what they weigh.
///
/// The rules these tests pin:
///
/// - **A fork is a full copy at the fork point.** The branch starts with what
///   the parent held at that moment, and the two lines are separate from then
///   on.
/// - **A fork does not touch its parent.** The parent keeps its entries, keeps
///   its byte total, and does not learn that the fork happened.
/// - **The branch is a whole environment.** Its own entries, its own byte
///   total, its own scopes — and the store's clock, limits and counters.
/// - **The parent edge is a name, and the names form a tree.** The root is
///   `main`, and `ancestors` walks the chain back to it.
/// - **A name is taken once.** The root's own name and an empty name are not
///   branches either.
///
/// The clock is manual in every test, so each of these is a number rather than
/// a race.

///|
/// A memory on a clock the test moves by hand.
fn branch_memory() -> @tesseract_memory.Memory {
  @tesseract_memory.new_memory_with_clock(
    @tesseract_memory.default_config().with_capacity(10),
    @tesseract_memory.memory_clock_manual(0L),
  )
}

///|
/// The root's name, so a test does not write it out.
fn root() -> String {
  @tesseract_memory.main_branch_name()
}

///|
/// A fork is a copy of the environment it was made from.
///
/// The branch holds everything the parent held at the fork point: every scope,
/// every entry. That is the whole of the fork — a full copy, taken at a
/// moment.
test "a fork is a copy of the environment it was made from" {
  let m = branch_memory()
  ignore(m.put("todo", "ship it"))
  ignore(m.scope("work").put("note", "call ada"))
  assert_true(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  assert_eq(m.get("todo"), Some("ship it"))
  assert_eq(m.scope("work").get("note"), Some("call ada"))
  assert_eq(m.size(), 2)
}

///|
/// A fork does not touch the environment it was made from.
///
/// The parent keeps every entry it had and its byte total, and the fork does
/// not move the memory: it is still on the root afterwards, so a caller that
/// forks and then writes does not write into the branch by accident.
test "a fork does not touch the environment it was made from" {
  let m = branch_memory()
  ignore(m.put("todo", "ship it"))
  let before = m.size_bytes()
  assert_true(m.fork("feature"))
  assert_eq(m.get("todo"), Some("ship it"))
  assert_eq(m.size_bytes(), before)
  assert_eq(m.size(), 1)
  assert_eq(m.current_branch(), root())
}

///|
/// The two lines do not share their entries.
///
/// A write in the branch does not reach the root, and a write in the root
/// after the fork does not reach the branch. A branch that could see the
/// parent's later writes would be a view of its parent rather than a line of
/// its own.
test "the two lines do not share their entries" {
  let m = branch_memory()
  ignore(m.put("todo", "ship it"))
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  ignore(m.put("todo", "ship the feature"))
  assert_eq(m.get("todo"), Some("ship the feature"))
  assert_true(m.switch_branch(root()))
  assert_eq(m.get("todo"), Some("ship it"))
  ignore(m.put("todo", "ship it later"))
  assert_true(m.switch_branch("feature"))
  assert_eq(m.get("todo"), Some("ship the feature"))
}

///|
/// A branch knows the branch it was forked from.
///
/// The parent edge is what makes the memory's history of the work legible: a
/// branch forked from the root says so, and a branch forked from a branch
/// says that.
test "a branch knows the branch it was forked from" {
  let m = branch_memory()
  ignore(m.fork("feature"))
  let branch = m.branch("feature").unwrap()
  assert_eq(branch.name(), "feature")
  assert_eq(branch.parent(), Some(root()))
}

///|
/// The root has no parent.
///
/// The root is the line every other branch was forked from, so it was not
/// forked from anything — and saying so is what lets a caller walk the chain
/// without a special case for the end of it.
test "the root has no parent" {
  let m = branch_memory()
  let root_branch = m.branch(root()).unwrap()
  assert_eq(root_branch.name(), root())
  assert_eq(root_branch.parent(), None)
}

///|
/// A chain of forks remembers every parent.
///
/// The chain of a branch forked from the root is the root and then the branch;
/// the chain of a branch forked from a branch is the root, then that branch,
/// then this one.
test "a chain of forks remembers every parent" {
  let m = branch_memory()
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  ignore(m.fork("spike"))
  assert_eq(m.ancestors("spike"), ["main", "feature", "spike"])
  assert_eq(m.ancestors("feature"), ["main", "feature"])
  assert_eq(m.ancestors(root()), ["main"])
}

///|
/// A fork of a branch is a branch of that branch.
///
/// The edge points at the branch the fork was made from, not at the root: the
/// chain is how the memory remembers how the work was split.
test "a fork of a branch is a branch of that branch" {
  let m = branch_memory()
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  ignore(m.fork("spike"))
  assert_eq(m.branch("spike").unwrap().parent(), Some("feature"))
  assert_eq(m.branch("feature").unwrap().parent(), Some(root()))
}

///|
/// A name is taken once.
///
/// The second fork of a name that is taken is refused, and the refusal leaves
/// the memory as it was: the branch is still the one the first fork made.
test "a name is taken once" {
  let m = branch_memory()
  assert_true(m.fork("feature"))
  assert_false(m.fork("feature"))
  assert_eq(m.branches(), ["feature", "main"])
}

///|
/// The root's name is the root's own.
///
/// The root is a branch — it is in the registry from the start — so its name
/// is a name that is already taken. A second line under it would be two lines
/// with one name, and the parent edge would say something that is not true.
test "the root's name is the root's own" {
  let m = branch_memory()
  assert_false(m.fork(root()))
  assert_eq(m.branches(), ["main"])
}

///|
/// An empty name is not a branch.
///
/// A branch with no name cannot be told from any other, and the branch edge
/// would have nothing to point at.
test "an empty name is not a branch" {
  let m = branch_memory()
  assert_false(m.fork(""))
  assert_eq(m.branches(), ["main"])
}

///|
/// Switching to the branch the memory is already in changes nothing.
///
/// The switch is a no-op that succeeds: the memory is where it was, the
/// entries are the ones it had, and the caller is told it worked. A switch
/// that failed would have said a branch that is there is not there.
test "switching to the branch the memory is already in changes nothing" {
  let m = branch_memory()
  ignore(m.put("todo", "ship it"))
  assert_true(m.switch_branch(root()))
  assert_true(m.switch_branch(root()))
  assert_eq(m.current_branch(), root())
  assert_eq(m.get("todo"), Some("ship it"))
  assert_eq(m.size(), 1)
}

///|
/// A memory of a capacity, on a manual clock, holding two entries.
///
/// Two entries in a store of two is a **full** store, so a third write has to
/// make room — which is the situation the limit tests need.
fn full_memory(capacity : Int32) -> @tesseract_memory.Memory {
  let m = @tesseract_memory.new_memory_with_clock(
    @tesseract_memory.default_config().with_capacity(capacity),
    @tesseract_memory.memory_clock_manual(0L),
  )
  ignore(m.put("a", "1"))
  ignore(m.put("b", "2"))
  m
}

///|
/// A branch spends the capacity for itself.
///
/// The capacity is the store's **setting**, and each environment spends it for
/// itself: a branch that was copied from a full root is full too, so a write
/// into it makes room by taking an entry out of the **branch** — never out of
/// the line it was forked from. A branch that shared the root's pool would be
/// a partition of one pool, and that is what a **scope** is, not what a branch
/// is.
test "a branch spends the capacity for itself" {
  let m = full_memory(2)
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  // The branch holds two entries, so the third makes room by taking one of
  // the branch's own.
  assert_true(m.put("c", "3"))
  assert_eq(m.size(), 2)
  // And the root still holds both of its own.
  assert_true(m.switch_branch(root()))
  assert_eq(m.size(), 2)
  assert_eq(m.keys(), ["a", "b"])
}

///|
/// A branch spends the byte budget for itself, and evicts inside itself.
///
/// The eviction that makes room is taken out of the **branch** — a branch that
/// took the root's entries to make room for its own would be losing the root's
/// work, which is the one thing a fork must not do.
test "a branch spends the byte budget for itself, and evicts inside itself" {
  let m = @tesseract_memory.new_memory_with_clock(
    @tesseract_memory.default_config().with_capacity(10).with_max_bytes(2L),
    @tesseract_memory.memory_clock_manual(0L),
  )
  ignore(m.put("a", "1"))
  ignore(m.put("b", "2"))
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  // The branch is at its budget, so the write makes room by taking one of the
  // branch's own entries.
  assert_true(m.put("c", "3"))
  assert_eq(m.size(), 2)
  assert_eq(m.size_bytes(), 2L)
  // The root still holds both of its own.
  assert_true(m.switch_branch(root()))
  assert_eq(m.size(), 2)
  assert_eq(m.keys(), ["a", "b"])
  assert_eq(m.size_bytes(), 2L)
}

///|
/// A branch that is not there is not a branch.
///
/// Looking one up finds nothing, switching to it fails, and it has no chain —
/// and the memory is left where it was, so a refused switch cannot change what
/// the next command writes to.
test "a branch that is not there is not a branch" {
  let m = branch_memory()
  assert_true(m.branch("nope") is None)
  assert_false(m.switch_branch("nope"))
  assert_eq(m.ancestors("nope"), [])
  assert_eq(m.current_branch(), root())
}

///|
/// Working in a branch leaves the root alone.
///
/// The memory's own methods address the branch it is in, and the root is
/// exactly where it was left — which is the whole point of a line of its own.
test "working in a branch leaves the root alone" {
  let m = branch_memory()
  ignore(m.put("todo", "ship it"))
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  ignore(m.put("todo", "ship the feature"))
  assert_eq(m.get("todo"), Some("ship the feature"))
  assert_eq(m.current_branch(), "feature")
  assert_true(m.switch_branch(root()))
  assert_eq(m.get("todo"), Some("ship it"))
  assert_eq(m.current_branch(), root())
}

///|
/// A scope follows the branch the memory is in.
///
/// A scope is a window onto the memory rather than a copy of it, so a scope
/// taken before the switch sees the branch, and sees the root again when the
/// memory goes back to it.
test "a scope follows the branch the memory is in" {
  let m = branch_memory()
  let work = m.scope("work")
  ignore(work.put("todo", "ship it"))
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  assert_eq(work.get("todo"), Some("ship it"))
  ignore(work.put("todo", "ship the feature"))
  assert_eq(work.get("todo"), Some("ship the feature"))
  assert_true(m.switch_branch(root()))
  assert_eq(work.get("todo"), Some("ship it"))
}

///|
/// The scopes of a branch are its own.
///
/// A branch copies the scopes it had at the fork point, and the scope in the
/// branch is a scope of the branch: writing into it does not reach the root's
/// scope of the same name.
test "the scopes of a branch are its own" {
  let m = branch_memory()
  ignore(m.scope("work").put("todo", "root work"))
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  assert_eq(m.scope("work").get("todo"), Some("root work"))
  ignore(m.scope("work").put("todo", "branch work"))
  assert_true(m.switch_branch(root()))
  assert_eq(m.scope("work").get("todo"), Some("root work"))
}

///|
/// A branch keeps its own byte total.
///
/// The copy weighs what it was copied from, the branch's own writes are
/// weighed against the branch, and the root's total is the root's own. A
/// branch that came back with a byte total it had never been given would be a
/// branch whose budget had grown behind its back.
test "a branch keeps its own byte total" {
  let m = branch_memory()
  ignore(m.put("a", "12345"))
  assert_eq(m.size_bytes(), 5L)
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  assert_eq(m.size_bytes(), 5L)
  ignore(m.put("b", "678"))
  assert_eq(m.size_bytes(), 8L)
  assert_true(m.switch_branch(root()))
  assert_eq(m.size_bytes(), 5L)
}

///|
/// A branch's entries expire against the store's clock.
///
/// The clock is the store's and does not move with the branch: time is time,
/// and a store that measured each branch against a different clock would be
/// measuring two different stores.
test "a branch's entries expire against the store's clock" {
  let m = branch_memory()
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  assert_true(m.put_with_ttl("k", "v", @tesseract_memory.ttl_absolute(1000L)))
  assert_eq(m.get("k"), Some("v"))
  assert_true(m.advance(1000L))
  assert_eq(m.get("k"), None)
}

///|
/// The version ring is the branch's own.
///
/// The branch's write keeps the value it replaced, and the root's ring is the
/// root's own: the history of a line belongs to that line.
test "the version ring is the branch's own" {
  let m = branch_memory()
  ignore(m.put("k", "root"))
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  ignore(m.put("k", "branch"))
  assert_eq(m.versions_of("k"), ["root"])
  assert_true(m.switch_branch(root()))
  assert_eq(m.versions_of("k"), [])
  assert_eq(m.get("k"), Some("root"))
}

///|
/// The store's reset forgets every branch.
///
/// The reset is the store's, so it forgets the root's entries and the
/// branches' entries alike. A store that kept one branch's entries while
/// dropping the others would be keeping a state nobody asked for.
test "the store's reset forgets every branch" {
  let m = branch_memory()
  ignore(m.put("a", "1"))
  ignore(m.fork("feature"))
  assert_true(m.switch_branch("feature"))
  ignore(m.put("b", "2"))
  m.clear()
  assert_eq(m.size(), 0)
  assert_eq(m.size_bytes(), 0L)
  assert_true(m.switch_branch(root()))
  assert_eq(m.size(), 0)
}

///|
/// Two handles on one memory see the same branches.
///
/// The registry is the memory's, so a handle taken before the fork sees the
/// fork, and a switch through one handle is a switch for all of them.
test "two handles on one memory see the same branches" {
  let m = branch_memory()
  let other = m
  assert_true(m.fork("feature"))
  assert_eq(other.branches(), ["feature", "main"])
  assert_true(other.switch_branch("feature"))
  assert_eq(m.current_branch(), "feature")
}
