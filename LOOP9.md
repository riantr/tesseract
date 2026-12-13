# LOOP 9 — the durable memory, and the two rules that keep it honest

`LOOP3.md` built the short-term memory, `LOOP4.md` audited it, `LOOP5.md` gave
it scopes, `LOOP6.md` gave it a weight, `LOOP7.md` gave it labels, `LOOP8.md`
gave it a pin. This one gives it a **checkpoint**: a `.db` file the memory is
written to and read back from, so a memory can be closed and reopened without
losing what it was holding.

The reason to add a checkpoint and not another dimension of scoring: the store
could already say how much an entry counts, what it is labelled and whether it
must not be thrown away — but every one of those facts died with the process.
A caller who wanted a memory to outlive the run had to keep the thing
somewhere else, which is the whole thing a memory is for.

This file is the plan and the record. The measured numbers below are the
acceptance criteria.

---

## What the baseline actually is

Measured against `74390e9` (v0.1.10): 361 tests, all green, 65 CLI checks, 45
window checks.

### What a caller could not say

| the caller wanted | v0.1.10 |
|---|---|
| to keep a memory across the process | no such thing — every entry was gone when the process ended |
| to know that a reopen brings back the entries that were *live* | no such thing — there was nothing to reopen |
| to know that a write the store refused left nothing behind | true of the store, and untestable against a file, because there was no file |

### The two rules the new shape follows from

1. **A reload brings back exactly the entries that were live** — not the expired
   ones. What comes back is the live set, not the written set.
2. **A refused write still leaves the store unchanged** — and the file with it.
   The store and the file are the same store.

---

## The shape of the thing

Six rules, and everything below follows from them.

1. **The checkpoint is a lattice of its own.** It never shares a cell with the
   sudoku records: they are different things with different rules, and a write
   that landed on the wrong one would be a bug in a layer neither of them knows
   about. The file is a *checkpoint container*, not a tesseract database a
   person would query.
2. **The deadline is absolute.** The checkpoint stores the instant an entry
   dies, not the lifetime it was given.
3. **The clock goes into the checkpoint, and comes back with it.**
4. **The checkpoint is swept before it is written**, so the file holds the live
   set.
5. **A checkpoint that does not fit the store it is opened with is refused**,
   rather than half-loaded.
6. **The side is fixed**, not derived from the capacity, so a file written by a
   store with a large capacity is readable by a store with a small one.

Rule 6 has a price and the price is the point of stating it: a durable memory
holds at most **255 entries** — one cell for the header, one for each entry.

> **Amended in 0.1.17 — rule 6 no longer holds, and rule 5 is the one that
> survives it.** The fixed side is what capped the tier at 255, which is below
> what one doubleML run files (219 entries before run metadata, value contexts,
> slices or history) and far below any cross-run history. The side is now chosen
> from the live entry count and recorded in the file, up to side 10 — **9999
> entries** — and a store of up to 255 entries still writes the side-4 file
> described here. The guarantee rule 6 was buying becomes the honest version of
> itself: a checkpoint is readable by any build whose largest side is at least
> its own, and one on a larger lattice is refused by name. See `QA.md` §12.

> **Amended in 0.1.18 — a rule this document never had, and it is the one that
> would have caught what 0.1.17 shipped.** A published package is not a tree; it
> is a tree **plus the dependency set it was measured against**, and both of
> those move on their own. The core library renamed an argument, made a type
> read-only and stopped promoting a trait method, and the pinned dependencies
> stopped compiling — so 0.1.17 was published and, on the current toolchain, a
> consumer could not build against it. The rule:
>
> 7. **The gate runs against what will ship, not against what is checked out.**
>    The vendored dependency snapshot (`.mooncakes/`) can disagree with the pins
>    in `moon.mod`, and a stale build directory makes `moon test` re-run an old
>    binary and report a pass without recompiling. So: before a release, delete
>    the build directory, and re-read the pins against the snapshot.
>
> The measurement that made this concrete is in `QA.md` §15: a clean clone of
> the `v0.1.17` tag failed `moon check --target wasm --deny-warn`, and the
> nested modules reported **9 of 9** against a dependency set that does not
> compile.

> **Amended in 0.1.19 — rule 7 does not cover the tool, and it should.** Rule 7
> says the gate runs against what will ship. What it does not say is that **the
> instrument has to be pinned too**. The previous round measured
> `moonbit_static_analysis@0.6.0` and `LunaFlow@0.1.40`; this round asked
> `@latest` again and got **0.6.1** and **0.1.41**. The same tree, the same
> 680 164 trace events, and LunaFlow's finding count went **138 → 86** because
> 0.1.41 dropped a whole finding family. Both rounds' numbers were honest; they
> were honest about **different tools**.
>
> 8. **A peer tool is recorded by version, and its index is rebuilt, not
>    inherited.** `@latest` is not a pin: two rounds of the same tree under
>    `@latest` produced two different sets of numbers, and a number nobody can
>    reproduce is not a measurement. The previous round's static-analysis run
>    also used a **stale interface index** that held proton 0.7.0 and sqlite3
>    0.2.4 while `moon.mod` had moved on — so "MSA-002 is a false positive" was
>    true, but it had been re-checked on a snapshot rather than on the pins.
>    Rebuild the index from the current pins before trusting a finding again.
>
> And one thing rule 7 misled this round into assuming, worth writing down
> because it is the opposite failure: a **contract** can make a finding's
> status change without making the code change. `floor_div` now carries
> `//@ requires b != 0;` and the deductive layer discharges it — **2 VCs
> proved** — while the abstract-interpretation layer still reports
> `DIVISION-BY-ZERO` on the same two lines, because it does not read contracts.
> Reporting only the proved number would have been a half-truth of exactly the
> kind rule 7 exists to prevent.

> **Amended again — there is a second format, and rule 2 has to say which one it
> is talking about.** This document was written on the assumption that a
> checkpoint is *the* format. It is now one of two. A durable memory can be
> written as a **markdown document** as well, and the reason is worth recording
> because it is not a convenience: an agent and a person both read and write
> markdown, and a working memory nobody can review is a memory nobody keeps up.
>
> 9. **A format carries what it is for, and says so.** The checkpoint carries
>    every field the tier has. The markdown document carries the three that are
>    content — scope, key, value — and nothing else: a deadline and a hit count
>    are **telemetry**, they change on a read, and a document that carried them
>    would gain a line in the diff every time somebody looked at it. So markdown
>    is a *notes* format with notes semantics, and rule 2 ("a reload brings back
>    exactly the entries that were live") reads, for it, as "a reload brings back
>    exactly what the document holds".
>
> Two failure modes drove the design, and both were already in this document in
> another form:
>
> - **Rule 5 was "a checkpoint that does not fit is refused rather than
>   half-loaded".** A truncated markdown file still parses, so it had to become
>   "a document with no end marker is refused rather than read short" — the same
>   promise, in the format where it is harder to keep.
> - **Rule 3 was "the clock goes into the checkpoint, and comes back with it".**
>   The document carries it the same way, in its front matter, for the same
>   reason: a store reopened on another timeline would find its entries at an age
>   they never had.
>
> What is *not* in the document is the part worth stating plainly: the format
> cannot hold a value that is nothing but whitespace, and a value whose line
> starts with `###` would end the entry early. The first is refused by the
> writer, naming the key; the second is escaped with a backslash, which is
> markdown's own escape and therefore still renders as the value it holds. A
> memory that cannot be written exactly is a memory that must not be written at
> all.

> **Amended again — a path that can create a thing must be able to address
> it.** The document could hold a key with spaces in it — `### where the build
> lives` is a heading somebody typed — and the command layer could neither
> write one nor address one. `put` took the first word as the key, so a key
> with spaces could not be made; `get` took the first word and **dropped the
> rest without saying so**, so `get two words` looked up `two`; and `del two
> words` deleted the key `two` and said nothing about the word it had thrown
> away. The two ends of a key were not the same key.
>
> 10. **A path that can create a thing must be able to address it.** What
>     `put` can write, `get` must be able to read, and `del`, `touch`, `pin`
>     and `unpin` must all name it the same way. A key with spaces in it is
>     written in quotes, and the quotes are not part of it. A command that
>     names **one** key refuses the words it was given rather than acting on
>     the first one — the silent-drop class is a defect everywhere else in
>     this repository, and it was a defect here too.
>
> The quoting is narrow on purpose, and the narrowness is what keeps what
> worked working: a quote opens a run **only at the start of a word** and
> **only if the run is closed**, so a JSON value reaches the store exactly as
> it was typed, and a quote nobody closed stays a quote instead of swallowing
> the rest of the line. A wider rule — every quote groups — would have broken
> the JSON value that `cli-smoke.mjs` already asserted, which is the first
> thing to check before changing a parser.
>
> And the format's half of it: a key with a line break in it, or with spaces
> around it, cannot be a heading — it would come back under a different name —
> so the writer refuses it, naming the key. Rule 9 said a format carries what
> it is for; this is the other half of that sentence: **a format refuses what
> it cannot carry, rather than carrying it as something else.** The refusal
> happens before anything is written, so a store that cannot carry a key does
> not leave a half-written document behind.
>
> The measurement that made it concrete is the file-level test: it writes a
> store holding a multi-word key, reads the document off the disk, and opens
> the file again — the key has to survive all three, or the path is not a path.

> **Amended again — the notes format grew a shape, and a version is history
> rather than content.** Two rules came out of it:
>
> 11. **A format grows its id when it grows a shape.** The notes document can
>     now carry the versions of an entry, and a build that does not know that
>     shape would read a version as part of the value — silently, in the middle
>     of somebody's note. So the id moved from `markdown-1` to `markdown-2`:
>     the older build refuses such a document and says which ids it reads, and
>     a document the older build wrote is still read. **The refusal is the
>     point** — a format that grew must not be read by a build that does not
>     know it, and the mutation that proves it is the reader with the version
>     heading turned off, which turns a value into
>     `"second\n\n#### was\n\nfirst"`.
>
> 12. **A version is history, and history is not content.** A version is not
>     live, a search does not find it, it is not counted against the byte
>     budget, and it can never cost a live entry its room. The last one is the
>     one that was argued about: counting the versions would let an old value
>     throw away a note that is still there, which is a worse lie than a
>     budget that does not count them — and the budget is about what the
>     memory holds **alive**, which is exactly what a version is not.
>
> The ring is four deep, because the question a caller asks is "what did this
> say before?" and four answers it. A write that puts the **same** value back
> is not a new version: the value did not change, so there is nothing to
> remember, and a ring full of copies of one value would answer no question.
>
> And the checkpoint carries none of it. It is swept to the live set, and a
> history is not live — so the versions of a checkpoint store are in memory and
> not in the file. A history is what a note is for, and the note is what the
> document is for.

---

## The four steps

### Step 1 — the package

`src/tesseract_memory_db`, a **separate package** rather than a change to
`src/tesseract_memory`. The file is a `.db`, and the `.db` adapter builds for
`native` and `wasm` only; putting it in the memory tier would take that tier
off `js` and `wasm-gc`. It mirrors the `tesseract_sqlite` precedent exactly.

### Step 2 — the format

One JSON object per cell. The first cell is the header — the format version and
the clock — and the cells after it hold the entries, one each.

Two details of the encoding matter:

- **An `Int64` is written as a JSON string.** JSON numbers are doubles, and a
  deadline can be `9223372036854775807`, which a double cannot hold exactly.
- **A `Double` is written as a JSON number**, because an importance of 0.5 is a
  number and reads better as one.

### Step 3 — the core learns to restore

`Memory::restore_entry` puts an entry back exactly as it was: the deadline it
had, the time it was added, how often it was read, when it was last seen. A
`put` builds a *new* entry — it stamps the time, it counts the hits from zero,
and it turns a lifetime into a deadline measured from now — which is right for a
write and wrong for a restore.

`Entry::make` is the constructor the other package can call: a public struct's
constructor is read-only across packages, so without it the durable store
could not build an entry at all.

### Step 4 — the shell

`cmd/memory_db` is the same commands as `cmd/memory` with a file behind them.
The commands moved into `src/tesseract_memory_cli`, a library both binaries
share: the two differ in **where the memory is kept**, not in what they can do
to it. The file is written after every command, so it is current when the next
command starts.

---

## What the measurement found

### The handle was the store, and nobody had said so

The first question of the loop was whether `DurableMemory::memory()` — which
returns the memory **by value** — hands back the store or a copy of it. A copy
would have its own clock, its own byte total and its own entry map, and the
checkpoint would then have been written from a different store than the one the
caller wrote to.

The existing suite already leaned on the answer: a test advanced the clock
through the handle and then checked the file, which only works if the handle
*is* the store. But "the suite happens to depend on it" is not a rule — it is a
coincidence that a refactor could break quietly. So it is now stated and
pinned: a test of its own, and a mutation that hands out a fresh memory
instead. The mutation is caught by five tests, and by that one first.

### The surviving mutation, and the fixture that was too weak

Two of the loop's rules survived a mutation, and both times the code was right
and the **fixture** was wrong. That is the finding worth keeping.

**The deadline was stored instead of the deadline.** The checkpoint wrote the
entry's `window_ms` where the `deadline` belonged. The test that should have
caught it wrote an entry at t=0 with a lifetime of 1000ms — so its deadline was
1000 *and* its lifetime was 1000, the same number, and the two could not be
told apart. The fixture was rewritten to write at t=500, where the deadline is
1500 and the lifetime is 1000, and the mutation died on the next run. A test
that cannot tell two values apart is not a test of the thing that differs
between them.

**The dead entry was taken in.** `restore_entry` refuses an entry whose time is
up, and the mutation removed that refusal. It *survived* — and the reason is
the store's own eager expiry: the dead entry was written, and then dropped at
the next observation, so nothing a caller could see was different. The store
never holds a dead entry either way.

But that is not the whole difference. A dead entry taken in **costs room**:
the store's room is spent on it, and the room comes out of a live one. So the
fixture was rebuilt around the room — the store's capacity drops to one entry,
the file holds a live entry and a dead one, and the reload has to choose. With
the refusal, the live entry keeps its place; without it, the dead entry evicts
the live one and is then dropped, and the store is empty. The assertion is
behavioural rather than a counter:

```moonbit
assert_eq(d.get("a-live"), Some("bbbb"))
```

The lesson is the one this repository keeps re-learning: **a rule whose
difference cannot be observed is not a rule yet.** The eager expiry hid the
first version of this one, and the fix was a harder fixture, not a weaker
claim.

### The clock, and the case the first version got wrong

The first version restored the checkpoint's clock whatever it was. That is
right for a **manual** clock — the entries in the file were written on that
timeline, and reading them on another would move them — and wrong for the
**system** clock, which is not a timeline at all: it is the host's clock, and
it says nothing about when anything was written. A checkpoint carrying it must
not turn a manual clock into the host's. The rule now says so, and the test
for it opens a file written on the host's clock with a manual clock and asks
which one is in force.

### A reload that read the clock and threw it away

`reload` read the checkpoint's clock and ignored it, while its own documentation
claimed the clock came back with the entries. The code was doing the honest
thing — the store keeps the clock it has, and the entries carry absolute
deadlines, so what is live is decided by that clock — and the documentation was
describing something else.

The fix was the documentation, and a test: the store's clock does not move on a
reload, and an entry that clock puts in the past does not come back.

---

## The numbers

| | v0.1.10 | v0.1.11 |
|---|---:|---:|
| tests | 361 | **376** |
| CLI checks | 65 | **80** |
| window checks | 45 | 45 |
| packages | 10 | **13** |
| durable entries | — | **255** |

Fifteen tests, fifteen CLI checks and three packages: `src/tesseract_memory_db`
(the store), `src/tesseract_memory_cli` (the shared command layer) and
`cmd/memory_db` (the binary).

Ten mutations were tried against the new code. Eight were caught the first time.
Two survived — the deadline written as a lifetime, and the dead entry taken in —
and both died once the fixture that could not tell the difference was rebuilt.
