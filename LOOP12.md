# LOOP 12 — branches: a parent edge and an environment of its own

`LOOP3.md` built the short-term memory, `LOOP4.md` audited it, `LOOP5.md` gave it
scopes, `LOOP6.md` gave it a weight, `LOOP7.md` gave it labels, `LOOP8.md` gave
it a pin, `LOOP9.md` gave it a checkpoint, `LOOP10.md` gave it kinds, `LOOP11.md`
gave it an index. The notes format and the version ring came after. This one
gives it **branches** — the parent edge and the branch-as-environment-state, so
a fork never touches the lattice and never moves a published signature.

The reason to add it in this loop: an agent that works on two things at once
needs two **states**, and the store had one. Writing the second thing into the
same keyspace meant the first thing had to be remembered by hand, and a fork
that did that was a fork that lost work.

---

## The three rules the new shape follows from

1. **A fork is a full copy at the fork point.** The branch starts with
   everything the branch it was forked from held at that moment — every scope,
   every entry, the byte total they weigh. The two lines then go their own
   ways.
2. **A fork does not touch its parent.** The parent keeps every entry it had,
   keeps its byte total, and does not learn that the fork happened. A fork that
   edited its parent would be a fork that lost work.
3. **The branch is a whole environment, not a partition of one.** It has its own
   entries, its own byte total, its own scopes, and it spends the limits **for
   itself** — a write into a branch evicts inside that branch, never in the
   line it was forked from. The clock and the counters are the store's and do
   not move with the branch; the limits are the store's *settings*, and each
   environment spends them for itself.

The parent edge is a **name**, and the names form a tree: the root is `main`,
every other branch was forked from one branch, and `ancestors` walks the chain
back to the root.

**Nothing here touches the core lattice.** `src/tesseract` is not in this
loop's diff at all: the sudoku store and the memory's branches are different
things with different rules, exactly as the checkpoint's own lattice is.

---

## The shape of the thing

`src/tesseract_memory/branch.mbt`, and the memory tier's own two fields.

| what | where | what it is |
|---|---|---|
| `Branch` | `branch.mbt` | one line: its name, its parent edge, its entries, its byte total |
| `Memory::fork(name)` | `branch.mbt` | forks the current environment into a new branch |
| `Memory::switch_branch(name)` | `branch.mbt` | works in another branch, in place |
| `Memory::current_branch()` | `branch.mbt` | the branch the memory is in |
| `Memory::branches()` | `branch.mbt` | the branches, in order |
| `Memory::branch(name)` | `branch.mbt` | one branch, by name |
| `Memory::ancestors(name)` | `branch.mbt` | the chain of parents, the root first |
| `main_branch_name()` | `branch.mbt` | the root's name — `main` |
| `Memory.registry` | `memory.mbt` | the branches, and the name of the current one |
| `Memory::clear` | `memory.mbt` | the store's reset — and it forgets **every** branch |

The memory's `entries` and `bytes` became `mut` fields. That is the whole
mechanism: a branch is a *different* environment, and switching branches swaps
the two in place, so a scope taken before the switch follows it — the scope is
a window onto the memory, and the memory is the one that moved.

### The language question that had to be measured first

The whole model rests on one thing the code could not be written until it was
known: **what a `mut` field does when its struct is copied.** A `Memory` is a
value, and a branch holds one.

It was measured, not assumed, with a throwaway probe that was deleted after it
had answered:

| question | answer |
|---|---|
| is a `mut` field shared between two copies of the struct? | **yes** — `b.n = 5L` changed `a.n` |
| is a `Map` field shared between two copies? | **yes** — the same map, mutated in place |
| do two separately built values have their own cells? | **yes** |
| is a `mut` field shared when the struct is held in a `Map`? | **yes** — the registry's branches share their byte totals with the handles taken from it |
| does assigning a new `Map` to a `mut` field show through the copies? | **yes** |
| does clearing a `Map` through a copy clear it for the original? | **yes** |

The last two are what make the switch work at all: `self.entries = target.entries`
is visible to every copy of the memory, which is why a scope taken before the
switch sees the branch.

---

## What the tests pin

`src/tesseract_memory/branch_test.mbt` — 22 tests, on a manual clock, so each
of them is a number rather than a race.

| the rule | the test |
|---|---|
| a fork copies the environment | *a fork is a copy of the environment it was made from* |
| a fork does not touch its parent | *a fork does not touch the environment it was made from* |
| the two lines do not share entries | *the two lines do not share their entries* |
| the parent edge | *a branch knows the branch it was forked from* |
| the root has no parent | *the root has no parent* |
| the chain of parents | *a chain of forks remembers every parent* |
| a fork of a branch is a branch of that branch | *a fork of a branch is a branch of that branch* |
| a name is taken once | *a name is taken once* |
| the root's name is the root's own | *the root's name is the root's own* |
| an empty name is not a branch | *an empty name is not a branch* |
| a branch that is not there is not a branch | *a branch that is not there is not a branch* |
| switching to the current branch is a no-op | *switching to the branch the memory is already in changes nothing* |
| working in a branch leaves the root alone | *working in a branch leaves the root alone* |
| a scope follows the branch | *a scope follows the branch the memory is in* |
| the scopes of a branch are its own | *the scopes of a branch are its own* |
| a branch keeps its own byte total | *a branch keeps its own byte total* |
| a branch spends the capacity for itself | *a branch spends the capacity for itself* |
| a branch spends the byte budget for itself | *a branch spends the byte budget for itself, and evicts inside itself* |
| a branch expires against the store's clock | *a branch's entries expire against the store's clock* |
| the version ring is the branch's own | *the version ring is the branch's own* |
| the store's reset forgets every branch | *the store's reset forgets every branch* |
| two handles see the same branches | *two handles on one memory see the same branches* |

Plus three at the seam (`src/tesseract_memory_cli/cli_test.mbt`), four in the
durable store (`src/tesseract_memory_db/store_test.mbt`), and one in the
markdown reader (`src/tesseract_memory_db/markdown_test.mbt`).

### What the limits do across a branch

The **capacity** and the **byte budget** are the store's *settings*, and each
environment spends them **for itself**. A branch copied from a full root is
full too, and a write into it makes room by taking an entry out of **the
branch** — never out of the line it was forked from.

That was measured rather than assumed: the first version of the test expected
the branch's write to be **refused**, and it was not. The memory tier evicts to
make room; it refuses only when everything is pinned or the content cannot fit
an empty store. So the rule is not "a branch has a pool of its own" — it is
"the eviction is taken inside the environment", which is what a **scope** does
inside the store. The clock and the counters stay the store's, and do not move
with the branch.

---

## The defect this loop found on the way

Writing the branch refusal turned up a defect that has nothing to do with
branches and is in the **published 0.1.21**: the markdown reader cannot read a
document whose manual clock stood at **zero**.

```
> cmd/memory_db --file notes.md --manual-clock "put a hello"
a -> hello
> cmd/memory_db --file notes.md --manual-clock "get a"
the document at notes.md is not one: the document says its clock is manual and gives no 'now'
```

`cmd/memory_db --manual-clock` starts its clock at zero, so the document it
writes carries `now: 0` — and the reader treated a zero as "the document gives
no instant". The two are different things, and the reader has to tell them
apart: **zero is a real instant**, and it is where a manual clock starts.

The fix is one type: the instant is an `Int64?` inside the reader, so "no
instant given" and "the instant is zero" are different answers. The published
surface does not move — `MarkdownDoc::clock_now` still returns an `Int64`, and
still reports zero for a system clock.

This is the second time in this loop that a test turned out to be measuring
something other than what it said. The first was the root's name, refused by
the wrong check; the second was the branch's capacity, expected to be refused
where the tier evicts. Both were fixed by asking what the code actually does
rather than what the test assumed.

---

## The mutants, and what each one killed

Every rule was proved by breaking it on purpose. Fourteen mutations, fourteen
reds:

| the mutation | the test that went red |
|---|---|
| the fork shares the parent's scope maps | *the two lines do not share their entries* |
| the parent edge is dropped | *a chain of forks remembers every parent* |
| the ancestor walk stops after one step | *a chain of forks remembers every parent* |
| the taken-name check is removed | *a name is taken once* |
| the branch's byte total is not saved back | *a branch keeps its own byte total* |
| the reset forgets only the current branch | *the store's reset forgets every branch* |
| an empty name is accepted | *an empty name is not a branch* |
| the root's name is accepted | *the root's name is the root's own* |
| a missing branch is accepted | *a branch that is not there is not a branch* |
| the durable store writes a branch into the file | *a store working in a branch is not written to the file* |
| the scope's refusal is removed | *a scope of a store working in a branch is refused before it writes* |
| the reload's refusal is removed | *a store working in a branch is not reloaded either* |
| the scope's clear writes a checkpoint | *a scope that clears itself writes the store in its own format* |
| the reader treats a zero instant as absent | *a document whose manual clock stood at zero parses* |

### One mutation found a test that was wrong

The eighth mutation — accepting the root's own name — **did not** turn the test
red. The test was passing for the wrong reason: `fork("main")` was being
refused by the *taken-name* check, because the root is in the registry from the
start, and the explicit root-name check was never the thing that refused it.

So the explicit check was **removed** rather than kept: it was a line of code
that no mutation could distinguish from the code around it, and a rule that
cannot be told apart from another rule is not a rule. The test now says what
is actually true — *the root's name is the root's own* — and the mutation that
removes the taken-name check turns it red.

This is the reason the mutants are run at all: a green test is a claim, and a
mutation is the claim's falsification attempt.

---

## The commands

The shared command layer grew three verbs, so the branch API is reachable from
non-test code — the public-surface audit's rule **A4.2** says a public symbol
referenced only by the module's own tests is a finding, and a waiver for it
would have been a claim the module does not back.

```
fork <name>       fork this branch into a new one, and work in it
branch            the branch the commands work in, and where it came from
branch <name>     work in another branch from here on
branches          the branches, and the line each was forked from
```

`cmd/memory` has them. `cmd/memory_db` **refuses** them: the file carries one
environment, and a branch written into it would come back as a plain set of
entries with the edge to its parent lost. The refusal happens before the work
is done, not after it cannot be undone.

The same refusal is in the library, and it is in **four** places, because a
guard that only some of the paths carry is a guard that can be walked around:

| where | what it refuses |
|---|---|
| `flush` — the one place every write to the file goes through | writing the file while in a branch |
| `DurableScope::act` — every scope write | the same, **before** the memory is touched |
| `DurableScope::clear` | clearing a scope of a store that is in a branch |
| `DurableMemory::reload` | reading the file back into a branch |

`DurableMemory::checkpoint` is **not** one of them, and the distinction is
worth keeping: it delegates to `flush` rather than deciding for itself, so a
new way of writing the file inherits the refusal instead of having to remember
to add it.

The scope's refusal comes **first** on purpose: a scope that changed the memory
and then failed to write would leave the memory and the file out of step, and
the next successful write would put the difference in the file.

Writing the guard also turned up a defect of its own: `DurableScope::clear`
called the checkpoint writer directly, so clearing a scope of a **markdown**
store wrote a checkpoint over the document — a file the store could no longer
read, with the scope already gone. It now goes through the same write as
everything else, and the test says so.

---

## The boundary of this increment

**What is done:** the data model, the parent edge, the branch environment, the
acceptance tests, the commands, the refusals that keep a file honest, and
one defect in the published reader that this loop turned up on the way.

**What is not done, and is deliberately not claimed:**

- **The branches do not survive the process.** The file carries one
  environment, and this increment refuses to flatten a branch into one. A
  durable format that carried the edges is a separate piece of work, with its
  own format id — the same shape the version ring took.
- **There is no merge.** A branch can be forked and worked in; there is no way
  to bring a branch's work back into the line it came from. The plan's own
  wording for this loop is *"a fork that does not touch the lattice or a
  signature"*, and a merge is a different operation with a different failure
  story.
- **The layers are still not a public axis.** That is Loop 4, and the plan says
  it happens only when real load demands it.
- **`src/tesseract` is untouched.** The lattice is not involved, and the
  checkpoint's own lattice is a separate one.
- **The branches do not have a shared budget.** Each environment spends the
  capacity and the byte budget for itself. A tree of branches therefore holds
  more entries in total than one store's capacity says — which is the cost of
  making a fork a separate environment rather than a partition of one pool.

---

## Measured

On `moon 0.1.20261126` (`moonc v1.0.0-rc1+3c0520448`).

| what | the number |
|---|---|
| the gate | fmt ✓ · check wasm/js/native/wasm-gc `--deny-warn` ✓ · **499/499** tests ✓ · wasm build ✓ · typos 1.50.3 ✓ · CLI **119/0** ✓ · window **45/0** ✓ |
| the public surface | **566** symbols (65 types / 182 fns / 309 methods / 10 consts), **0 findings**, no signature moved |
| the interface drift | **11** symbols the registry does not have yet — what the next release reconciles |
| the hostile sweep | **104** deliverable hostile cases refused cleanly (15 undeliverable: the OS command-line limit, pre-existing) |
| SAST | 0 errors, 0 warnings |
| coverage | whole module **3819/5365 = 71.2 %** · libraries **3819/4845 = 78.8 %** · `src/tesseract_memory` **89.4 %** · `branch.mbt` **97.6 %** |
| duplicate code | **27** blocks / **174** lines over 76 files — the branch model added **no** duplicated block |
| the nested modules | `qa/contract_probe` **9/9** and `qa/fuzz` **6/6**, gated again against the **published** package |
| the branch model's cost on the write path | the refusal's own comparison on a file write is **3 ns** (2–5 ns over **10⁸** calls), against a put of **12–22 ms** on this machine; the write path and the memory's construction are **not resolved** against the pre-Loop-3 tree — the run-to-run spread inside one side is wider than the distance between the two sides |

### The performance rows were not re-measured

The machine ran at **57–88 %** load for both attempts, and the desktop app and
the agent itself are the load. An exponent fitted over a busy machine is not
comparable with one fitted over a quiet one, so `QA.md`'s rows **13** and **14**
keep the **0.1.21 record** and are marked as **not re-measured this round**.

What the branch model adds to the measured path was measured instead, with a
throwaway probe that was deleted once it had answered:

| what | how | the number |
|---|---|---|
| the refusal on a file write | the same comparison **10⁸** times, against an empty loop | **2–5 ns** per call, median **3 ns** |
| the write path as a whole | the pre-Loop-3 tree (**e37eaa5**) against this one, interleaved, **6** rounds of **255** puts | **not resolved** — **2410–6524 ms** on one side, **3215–5623 ms** on the other |
| building a memory | the same probe in both trees, **4** rounds with the order of the two sides alternating, **10⁶** constructions | **not resolved** — the tree *without* the registry measured **411–415 ns** against **333–348 ns** with it, and the order alternating does not change the sign |

Two of the three are negative results, and they are recorded as such rather
than turned into a claim: the sign is impossible for the code — the tree with
the registry does strictly more work — so the difference is **not attributable**
to the branch model, it belongs to the two builds. What can be said is
structural — the refusal is one field read and one string comparison per file
write, and the registry is one map with one entry per memory built — and the
only one of those the machine could resolve is the comparison, at **3 ns**:
more than six orders of magnitude below the put it sits in.

### The one uncovered line

`branch.mbt:256` is the `None` arm of `save_current` — the case where the
branch the memory says it is in is not in the registry. That cannot happen: the
root is in the registry from the start, and `switch_branch` only ever sets the
current name to one it has found. The arm is kept rather than turned into a
crash, and it is reported here rather than left to look like coverage that
means something.

---

## Notes for whoever reads this next

- **The `branches` field was renamed to `registry`** because a field and a
  method of the same name in one struct is a trap: `self.branches` means the
  map in one place and the method in another, and the next reader has to work
  out which one the compiler picked.
- **A copy of a `Memory` shares its environment.** That is what makes the
  switch work, and it is also what makes a fork need a *deep* copy: the outer
  map is shared, so each scope inside it has to be copied too, or a write in
  the branch would land in the parent.
- **The entries are shared, not copied, inside a scope.** An entry is a value
  and is never edited in place — it is replaced — so sharing one costs nothing
  and copies nothing twice.
- **The byte total is the memory's while it works and the branch's while it is
  away.** That is the only state the branch has to be given back, and it is
  what `save_current` is for.
