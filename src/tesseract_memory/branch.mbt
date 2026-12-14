///|
/// The branches of a memory: parent edges, and an environment of their own.
///
/// A branch is **a line of the memory's development**. It has two things: the
/// **parent edge** that says which line it was forked from, and the
/// **environment** it holds — the entries, and what they weigh.
///
/// The three rules everything else follows from:
///
/// - **A fork is a full copy at the fork point.** The new branch starts with
///   everything the branch it was forked from held at that moment, and the
///   two lines then go their own ways. A fork is not a view of its parent and
///   not a promise to merge back: it is the parent's state, taken at a
///   moment, and the branch's own state after that.
/// - **A fork does not touch its parent.** The parent keeps every entry it
///   had, keeps its byte total, and does not learn that the fork happened.
///   A fork that edited the parent would be a fork that lost work.
/// - **The branch is a whole environment, not a partition of one.** It has its
///   own entries, its own byte total, its own scopes, and it spends the
///   limits **for itself**: a write into a branch makes room by taking an
///   entry out of that branch, never out of the line it was forked from. A
///   branch that shared the root's pool would be a partition of one pool, and
///   that is what a scope is.
///
/// The **clock** and the **counters** are the store's, and they do not move
/// with the branch: time is time, and a store that measured each branch
/// against a different clock would be measuring two different stores. The
/// **limits** are the store's settings, but each environment spends them for
/// itself — the settings are one, the spending is per environment.
///
/// The parent edge is a **name**, and the names form a tree: the root is
/// `main`, every other branch was forked from one branch, and `ancestors`
/// walks the chain back to the root. A branch forked from a branch is a
/// branch of that branch, so the memory keeps the history of how the work
/// was split.
///
/// Nothing here touches the lattice of the core package, and nothing here
/// changes a signature that has already been published: a branch is an
/// addition to the memory, and a caller that has never heard of one goes on
/// working exactly as before.
pub fn main_branch_name() -> String {
  "main"
}

///|
/// One line of a memory's development.
///
/// The fields are **private**: a branch is the memory's own bookkeeping, and a
/// caller that could write the parent edge could make a tree that has no root
/// and no end.
pub struct Branch {
  priv name : String
  priv parent : String?
  priv entries : Map[String, Map[String, Entry]]
  priv mut bytes : Int64
}

///|
/// The name of the branch.
pub fn Branch::name(self : Branch) -> String {
  self.name
}

///|
/// The branch this one was forked from, or `None` for the root.
///
/// The root has no parent because it was not forked from anything: it is the
/// line every other branch was forked from.
pub fn Branch::parent(self : Branch) -> String? {
  self.parent
}

///|
/// The branch the memory is working in.
///
/// A memory that has never been forked works in `main` — the root is a branch
/// like any other, and naming it is what lets a caller say where it is
/// without a special case for "nowhere".
pub fn Memory::current_branch(self : Memory) -> String {
  self.current
}

///|
/// The branches this memory knows, in order.
///
/// The root is one of them: it is the line the others were forked from, and a
/// caller asking what branches exist wants the whole tree, not the tree with
/// its root cut off.
pub fn Memory::branches(self : Memory) -> Array[String] {
  let out : Array[String] = []
  for (name, _) in self.registry.iter() {
    out.push(name)
  }
  sort_strings(out)
  out
}

///|
/// One branch, by name.
///
/// `None` when there is no branch of that name. The root is a branch too, so
/// `branch(main_branch_name())` is the root and its parent is `None`.
pub fn Memory::branch(self : Memory, name : String) -> Branch? {
  self.registry.get(name)
}

///|
/// Fork the environment the memory is in into a new branch.
///
/// The new branch starts with **everything** the current branch held at this
/// moment: every scope, every entry, and the byte total they weigh. That is
/// the whole of the fork — a full copy, taken at the fork point, and the two
/// lines are separate from then on.
///
/// The parent edge is the branch the fork was made from, so the memory keeps
/// the history of how the work was split: a branch forked from another branch
/// remembers that branch, and `ancestors` walks the chain back to the root.
///
/// The fork does **not** touch the branch it was made from. It keeps every
/// entry it had and its byte total, and it does not learn that the fork
/// happened: a fork that edited its parent would be a fork that lost work.
///
/// A name that is already taken is refused, and so is an empty one — a branch
/// with no name cannot be told from any other. The root's own name is a name
/// that is already taken: the root is a branch, and it was there first.
///
/// Returns false when the fork was refused. The memory is left as it was.
pub fn Memory::fork(self : Memory, name : String) -> Bool {
  if name.is_empty() {
    return false
  }
  if self.registry.get(name) is Some(_) {
    return false
  }
  self.registry.set(name, {
    name,
    parent: Some(self.current),
    entries: copy_entries(self.entries),
    bytes: self.bytes,
  })
  true
}

///|
/// Work in another branch.
///
/// The branch's own entries become the memory's entries, and the branch the
/// memory was in keeps its own: the two lines are separate, and this is how a
/// caller moves between them.
///
/// The switch is **in place** — the memory a caller holds is the memory that
/// changes, and the scopes taken before the switch follow it, because they
/// are windows onto the same memory rather than copies of it.
///
/// The **clock** and the **counters** are the store's and do not move with the
/// branch: time is time, and a store that measured each branch against a
/// different clock would be measuring two different stores.
///
/// The **limits** are the store's settings, and each environment spends them
/// for itself: a branch that was copied from a full root is full too, and a
/// write into it makes room by taking an entry out of the branch — never out
/// of the line it was forked from.
///
/// Returns false when there is no branch of that name, and the memory is left
/// where it was.
pub fn Memory::switch_branch(self : Memory, name : String) -> Bool {
  let target = match self.registry.get(name) {
    None => return false
    Some(branch) => branch
  }
  if name == self.current {
    return true
  }
  // The branch being left keeps what was written into it, and the branch
  // being entered brings its own entries and its own byte total.
  self.save_current()
  self.entries = target.entries
  self.bytes = target.bytes
  self.current = name
  true
}

///|
/// The chain of branches a branch was forked from, the root first.
///
/// The chain of a branch forked from the root is the root and then the
/// branch; the chain of a branch forked from a branch is the root, then that
/// branch, then this one. A branch that is not there has no chain.
///
/// The walk stops at a name that is not a branch. The edges are made when a
/// branch is forked, so the chain cannot be broken — but a walk that cannot
/// end is worse than a walk that stops, so it is bounded as well.
pub fn Memory::ancestors(self : Memory, name : String) -> Array[String] {
  let out : Array[String] = []
  let mut at = name
  let mut steps = 0
  while steps < 64 {
    match self.registry.get(at) {
      None => break
      Some(branch) => {
        out.push(branch.name)
        match branch.parent {
          None => break
          Some(parent) => at = parent
        }
      }
    }
    steps = steps + 1
  }
  let reversed : Array[String] = []
  let mut i = out.length() - 1
  while i >= 0 {
    reversed.push(out[i])
    i = i - 1
  }
  reversed
}

///|
/// The registry a new memory starts with: the root, and nothing else.
///
/// The root's slot holds the **same** map of entries the memory holds, so the
/// two are one environment rather than two that happen to look alike. That is
/// what lets the memory swap environments in and out without the root's
/// entries being copied at every switch.
fn root_branches(
  entries : Map[String, Map[String, Entry]],
) -> Map[String, Branch] {
  let branches : Map[String, Branch] = Map([])
  branches.set(main_branch_name(), {
    name: main_branch_name(),
    parent: None,
    entries,
    bytes: 0L,
  })
  branches
}

///|
/// A copy of a map of scopes, with a copy of every scope in it.
///
/// The copy is **deep**: each scope becomes a map of its own, so a write into
/// the copy cannot reach the entry it was copied from. The entries themselves
/// are values and are shared — an entry is never edited in place, it is
/// replaced — so sharing them costs nothing and copies nothing twice.
fn copy_entries(
  source : Map[String, Map[String, Entry]],
) -> Map[String, Map[String, Entry]] {
  let out : Map[String, Map[String, Entry]] = Map([])
  for (scope, inner) in source.iter() {
    let copy : Map[String, Entry] = Map([])
    for (key, entry) in inner.iter() {
      copy.set(key, entry)
    }
    out.set(scope, copy)
  }
  out
}

///|
/// Writes the environment the memory is in back into the branch it belongs to.
///
/// The entries are already there — the branch's map is the map the memory
/// writes into — but the byte total is the memory's, and the branch has to be
/// given it back before the memory leaves it. A branch that came back with
/// the byte total it had when it was left would be a branch whose budget had
/// grown behind its back.
fn Memory::save_current(self : Memory) -> Unit {
  match self.registry.get(self.current) {
    None => ()
    Some(branch) => branch.bytes = self.bytes
  }
}
