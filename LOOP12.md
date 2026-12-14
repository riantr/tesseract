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
   entries, its own byte total, its own scopes — and the store's clock, limits
   and counters, which are the store's whatever branch it is in.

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

`src/tesseract_memory/branch_test.mbt` — 20 tests, on a manual clock, so each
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
| a branch expires against the store's clock | *a branch's entries expire against the store's clock* |
| the version ring is the branch's own | *the version ring is the branch's own* |
| the store's reset forgets every branch | *the store's reset forgets every branch* |
| two handles see the same branches | *two handles on one memory see the same branches* |

Plus three at the seam (`src/tesseract_memory_cli/cli_test.mbt`) and one in the
durable store (`src/tesseract_memory_db/store_test.mbt`).

---

## The mutants, and what each one killed

Every rule was proved by breaking it on purpose. Ten mutations, ten reds:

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

The same refusal is in the library, in `DurableMemory::checkpoint` — because a
caller who forks the memory a durable store hands out would otherwise get a
file that had silently lost an edge.

---

## The boundary of this increment

**What is done:** the data model, the parent edge, the branch environment, the
acceptance tests, the commands, and the two refusals that keep a file honest.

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

---

## Measured

On `moon 0.1.20261126` (`moonc v1.0.0-rc1+3c0520448`).

| what | the number |
|---|---|
| the gate | fmt ✓ · check wasm/js/native/wasm-gc `--deny-warn` ✓ · **493/493** tests ✓ · wasm build ✓ · typos 1.50.3 ✓ · CLI **119/0** ✓ · window **45/0** ✓ |
| the public surface | **566** symbols (65 types / 182 fns / 309 methods / 10 consts), **0 findings**, no signature moved |
| the interface drift | **11** symbols the registry does not have yet — what the next release reconciles |
| the hostile sweep | **104** deliverable hostile cases refused cleanly (15 undeliverable: the OS command-line limit, pre-existing) |
| SAST | 0 errors, 0 warnings |
| coverage | whole module **3819/5365 = 71.2 %** · libraries **3819/4845 = 78.8 %** · `src/tesseract_memory` **89.4 %** · `branch.mbt` **97.6 %** |
| the nested modules | `qa/contract_probe` and `qa/fuzz` build against the **published** package and are untouched by this loop |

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
