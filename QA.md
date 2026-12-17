# QA — a deep sweep across twenty-two dimensions

Measured against the tree that ships as **v0.1.22** — the release that adds the
**branches** (`LOOP12.md`) and lets a document whose clock stood at zero be read
again — after the tree that shipped as **v0.1.21**, the release that lets a key
have spaces and a note say what it said before.
The sweep itself was run against the **v0.1.19** tree. Row **17**
(`moonbit_static_analysis@0.6.1`) still carries that round's numbers; row **18**
was re-measured against **this** tree with **0.1.50** — the LunaFlow that
`@latest` resolves to — nine releases after the **0.1.41** §14 recorded, and the
same tree was measured again under **0.1.41** so the move of the tool is
separated from the move of the tree (see *The LunaFlow sweep*). Every other row
has been re-measured against this tree — **except rows 13 and 14**, the
performance and load rows, which the branch round could not re-measure on a
loaded machine and which keep the **0.1.21 record** (see *What is not
claimed*). Row **22** is new this round: the peer SAST analyser
`riantr/LunaShield@0.4.15` was run against this tree (see *The LunaShield
sweep*). Every number below was produced by a tool in `qa/` or by a named
analyser, and every tool prints where its number came from. A number that could
not be measured says so instead of carrying an estimate.

**The branch rows are published now.** The branches ship in **0.1.22**, so the
symbol counts (rows 6 and 7) and the test count (row 4) are both the tree's and
the registry's: the contract audit reports **0 drift** — the tree and the
published index name the same **566** symbols, and all **15** interface files
are byte-identical. The rows that measure behaviour the branches do not change
(integration, Gherkin, E2E, DAST, SAST, fuzz, performance, load) moved by
nothing, because the behaviours they measure did not move — and the two
**nested modules** were gated again against the published package (**9/9** and
**6/6**), which they are the only tests that can be.

**The round §14 records was QA'd by the two published analysers** —
`riantr/moonbit_static_analysis@0.6.1` and `riantr/LunaFlow@0.1.41` — and the
verdict they produced is the one in §16: **no defect in the code** (86 findings,
18 of them checkable and all 18 still false), **two verification conditions
proved** where the previous round could prove none, and **one real defect**,
which was not in the code: `cmd/sa`, the CLI that stores a static-analysis run,
had never been run against a live scan, and it had been reading the analyser's
file headers wrong since the analyser changed its grammar.

**Both analysers moved between the two rounds**, and that is a fact about the
record rather than about the code: `@latest` is not a pin. The previous round
measured `moonbit_static_analysis@0.6.0` and `LunaFlow@0.1.40`; this round
measured **0.6.1** and **0.1.41**, and the same tree gives a different set of
numbers — LunaFlow's findings go from 138 to 86 because 0.1.41 dropped a whole
finding family. Row **18** adds a third measurement: on **this** tree 0.1.41
reports **90** findings and **0.1.50** reports **126**, so the +36 is the
tool's own nine releases and not the tree's (the tree's move, at a constant
0.1.41, is +4 — see *The LunaFlow sweep*). A peer analyser has to be recorded
**by version and by tree**, or the next round cannot compare with this one.

The sweep that found the defects ran against 0.1.13. This round **acted on what it
found**: the findings that were defects are fixed, the findings that were questions
about what the package should offer are answered and recorded, and every number
below was re-measured afterwards — **except the two the record names**: the
performance and load rows (**13** and **14**) were **not** re-measured in the
branch round, because this machine could not produce figures comparable with the
quiet-machine record, and the rows say so rather than carrying a number this
round did not measure.

**v0.1.15 is the published version this round starts from, and 0.1.16 is that
same tree made to build.** Nothing in 0.1.16 changes behaviour: the package that
failed to type-check on `moon 0.1.20261102` was `src/tesseract_memory_db`, and the
fix is the spelling of a type. The dimensions that measure behaviour — unit,
integration, Gherkin, E2E, DAST, SAST, coverage, fuzz, performance, load — were
measured on this tree, and they moved by nothing, because the behaviours they
measure did not move. The two dimensions that **count symbols** (API, contract)
were re-measured, because those counts did move: **529** symbols and **291**
methods, up six by methods this release makes explicit.

**v0.1.16 is now published, and the artifact builds.** The registry's latest
version is 0.1.16 with `build_status: success` and `license: MIT`, and the probe
that only ever reads the **published** package — the one that reproduced the
defect against 0.1.15 — passes **9 of 9** against it. `qa/fuzz` passes **6 of 6**
against the same artifact. See "The tree stopped building on the toolchain it was
measured on" below for what that probe was reading before.

**0.1.17 is a cap, and the cap was the blocker.** A durable memory held 255
entries — a side-4 checkpoint lattice, one cell for the header and one per entry
— and the capacity was checked against it at open, so a store opened with room
for 5000 was refused before the file was touched. The need is not marginal: one
static-analysis pass files 150 entries and one doubleML run files 219 **before**
run metadata, value contexts, slices or history, and no cross-run history fits in
255 at all. The lattice side is now chosen from the live entry count and recorded
in the file, up to side 10, so the ceiling is 9999. What moved, and is
re-measured below: the symbol count (+2, both new fns), the interface files (now
**15 identical, 0 differing** — the published 0.1.18 is byte-identical to this
tree), and the load
curve, which now runs past the old ceiling. The suite grew six tests, 422 → **428**,
one per loss the change closes and one per boundary of the new cap.

Two tools that reported on processes which never ran were fixed in the same
round: `qa/perf.mjs` printed *"1000 puts: 1 ms"* for a spawn the OS had refused,
and `gui-smoke.mjs` exited 0 while running no check at all (see 13 below). Both
now fail instead of reporting.

**0.1.18 is the release that makes the published 0.1.17 build again.** 0.1.17
raised the durable memory's ceiling from 255 entries to 9999 and was published
against a dependency set that the current core no longer accepts: sqlite3 0.2.4
builds a `lexbuf.StringScanner` the core has made read-only, this package's
eleven `StringBuilder(size_hint=)` call sites use a renamed argument, and the
`tonyfettes/xlog@0.4.2` that proton 0.7.0 pulls relies on a `to_string` the core
no longer promotes. A consumer that imports the sqlite3-backed packages cannot
build against 0.1.17 at all. 0.1.18 moves to sqlite3 0.2.5, proton 0.10.1 (and
xlog 0.5.1 with it), async 0.22.11, x 0.5.9 and doubleML 0.164.70, and renames
the eleven call sites. **Nothing about the published surface changes** — 531
symbols, the same signatures, the same behaviour — and the analyser's counters
are identical before and after the rename. See §14 and §15.

**0.1.22 is the release that gives a memory branches, and lets a document whose
clock stood at zero be read again.** `Memory::fork` forks the environment into a
new branch — a full copy at the fork point — and `Memory::switch_branch` works in
another branch in place; each branch has its own entries and its own byte total,
and spends the limits for itself. A file carries one environment, so the durable
store refuses a branch in `flush`, `DurableScope::act`, `DurableScope::clear` and
`reload`. The markdown reader now tells "the instant is zero" from "no instant
given": `cmd/memory_db --manual-clock` writes `now: 0`, and 0.1.21 could not read
that document back. The dependency pins are **unchanged** — all six were current
when the release was cut. The published surface is **566** symbols, up from 555,
and the suite grew 469 → **499** (30 new). See [`LOOP12.md`](LOOP12.md).

**0.1.21 is the release that lets a key have spaces and a note say what it said
before.** A key is addressed with **quotes**, not joined — joining the words
would have let `get` find a key `put` could never create — and a command that
names one key now refuses the extra words instead of dropping them. And an
entry keeps the values it held earlier: the **version ring**, four deep, in the
document under `#### was`, made only when the value changes. A version is
**history, not content** — not live, not searchable, and not counted against
the byte budget, so a superseded value can never cost a live note its room. The
document's format id moved to **markdown-2**, so a build that does not know the
version sections refuses the document rather than read a version as part of the
value. The dependency pins move with it: **proton** and **proton_contract**
**0.11.1 → 0.11.5**. The published surface is **555** symbols, up from 548,
and the suite grew 443 → **469**.

0.1.15 itself carries no behaviour change: it is the **logo** (the artwork from
the attachment, at 438×438 and 1024×1024), the move from **Apache-2.0 to MIT**,
and a README restructured to the shape `riantr/pyroduct@0.1.35` uses. The
published surface is identical to 0.1.14's — 523 symbols, 0 mismatches, 0
drift — which is the point: a release that changes the documentation and the
license should not change what a consumer's code has to compile against.

---

## The numbers

| # | dimension | the number | the tool |
|---|---|---|---|
| 1 | **SAST** | 76 files / 14 packages, **0 errors, 0 warnings**; 15 `unwrap`s classified as 8 guarded, 4 bounded, 3 waived, **0 unproven**; **0** SQL concatenations; 108 `Int64`→`Int` narrowings measured | `node qa/sast.mjs` |
| 2 | **DAST** | **119** hostile argv vectors against 5 binaries; **104** deliverable, all refused cleanly; 15 undeliverable (the OS command-line limit); **0 crashes, 0 hangs** | `node qa/dast.mjs` |
| 3 | **Dependency / SCA** | **22** modules in the closure, **6** direct pins, every direct pin current — **two of them moved with this release** (proton **0.11.5**, proton_contract **0.11.5**); 0 yanked; vendored SQLite **3.49.1** against upstream 3.54.1; **14** NVD advisories, **0** reachable; **3** transitive pins behind and not movable here — the pin belongs to the package that depends on them | `node qa/deps.mjs` |
| 4 | **Unit** | **499 tests, 499 passed, 0 failed**, on 4 check targets under `--deny-warn`; the two nested modules pass **9/9** and **6/6** on `native`, against the **published** package | `moon test --target wasm --deny-warn` |
| 5 | **Integration** | **22** production edges across 14 packages (+1 test-only); **11** crossed by an in-tree test that names the other package; **11** covered only from outside the package | `node qa/integration.mjs` |
| 6 | **API** | **566** public symbols (65 types, 182 fns, 309 methods, 10 consts); naming **100 %** conformant; **0 findings** — including the two the new format first produced (`to_markdown` was dead API and was deleted; `open_with_clock` is a waived pre-existing entry point) | `node qa/api.mjs` |
| 7 | **Contract** | **566** symbols against the published 0.1.22: **0** working-tree defects, **0** in the drift; the published interface files: **15 identical, 0 differing**; the probe passes **9 tests, 9 passed** and `qa/fuzz` **6/6** against the artifact; **3** published-artifact findings (the registry's index naming `cmd/*` types, reproduced by every re-publish); **0** checks skipped | `node qa/contract.mjs` |
| 8 | **Component** | **8** library packages, coverage from **24.6 %** (`tesseract_memory_cli`) to **97.4 %** (`tesseract_sqlite`); **0** API findings across the module's packages | `node qa/api.mjs`, `node qa/coverage.mjs` |
| 9 | **Gherkin** | **7** features, **54** scenarios, **222** steps, **54/54** pass | `node qa/gherkin.mjs` |
| 10 | **E2E** | **80** commands across **5** CLIs mapped onto **4** layers; **0** exercised by no layer; **5** exercised only by the unit suite; `cmd/sa` is now **driven live** against a real analyst run, which is what found §16's defect | `node qa/e2e.mjs` |
| 11 | **Coverage** | whole module **3819/5365 = 71.2 %**; libraries **3819/4845 = 78.8 %**; binaries **0/520**; `src/tesseract_memory` **89.4 %**, `branch.mbt` **97.6 %** — the one uncovered line is the unreachable arm in `save_current`, reported in `LOOP12.md` rather than left to look like coverage that means something | `moon coverage analyze -- -f cobertura`, `node qa/coverage.mjs` |
| 12 | **Fuzz** | **6** properties × **3000** rounds ≈ **18,000** hostile statements, all pass, error vocabulary closed | `cd qa/fuzz && moon test --target native` |
| 13 | **Performance** | **not re-measured this round** — the machine ran at **57–88 %** load, and a busy machine's figures are not comparable with the quiet-machine record, so these are the **0.1.21 numbers** (over **two clean runs**): index rebuild exponent **0.73–0.74**, lookup **0.72–0.76**; the index's own share **0.29–0.35 ms/entry** against the store's **1.33–1.40 ms/entry**; checkpoint write **0.16–0.19**, size **0.52**; lattice cost **1.04–1.06**; opening the store **0.87–0.88**. What the branch model added to this path **was** measured: the refusal's own comparison on a file write is **3 ns**, more than six orders of magnitude below the put it sits in, while the write path as a whole is **not resolved** against the pre-Loop-3 tree (see below) | `node qa/perf.mjs` |
| 14 | **Load** | **not re-measured this round** — the same reason as row 13; these are the **0.1.21 numbers**: the durable store over 50 → 400 puts: exponent **1.20–1.22** — the cost of a put grows with the store; per-put **4.78–5.16 → 8.25–10.70 ms** (ratio 1.73–2.07×), the range now reaching past the old 255 ceiling. A command against a store of N entries costs one whole checkpoint write: **35–38 ms** at 50, **74–86 ms** at 255, **542–619 ms** at 1000 — the price of the new ceiling. The SQL store's own statements sit below the log clock's resolution (ratio 1.00–1.50×, **not resolved**) | `node qa/perf.mjs` |
| 15 | **Duplicate code** | **27** duplicated blocks / **174** duplicated lines over 76 files (20 blocks in library code, 7 in tests) — four of the library blocks were a fact written out twice, and are now one fact (§16); the branch model added **no** duplicated block | `node qa/dup.mjs` |
| 16 | **Metrics** | this table; and the defects below, with the proof that each one was real | — |
| 17 | **Peer static analysis** | `moonbit_static_analysis@0.6.1`: 91 files, **81 understood (89.0 %)**, **actionable = 0**; 651 notices, all scope limits; **9** withheld; the 10 partly-read files are one parser blind spot — a **tuple pattern in a `for` header**, of which this package has 38 — and the interface index was rebuilt from the **current** pins this time, not from a stale snapshot | `moonx riantr/moonbit_static_analysis@latest . --extern-iface-dir .repos` |
| 18 | **Peer trace analysis** | `LunaFlow@0.1.50 --funnel`: **80** files (every `.mbt`), **1440** functions of which **926** were entered, 10 **760** statements read (**10 682** understood, **99.2 %**), **851 579** trace events over 146 **808** steps, 13 taint sinks, level 3, **126** distinct findings (**269** observations before de-duplication) — 67 error / 56 warning / 3 info, 51 certain / 75 unknown — with **no dynamically witnessed counterexample** anywhere in the run; by family: **52** coverage gaps (`BUDGET-EXCEEDED`: 44 at the 2,000-step function cap, 8 at depth 6), **51** certain may-claims each discharged at its guard or its caller, **23** taint provenance/assumption rows and **3** abstract-reachability rows (see *The LunaFlow sweep*, including the 13-function probe that measures which guard shapes the interval domain carries). L3 reports **2 VCs proved, 0 failed, 0 unknown**, `contracts_found = 1`. Recorded with a controlled **0.1.41** run on the same tree (**90** findings): §14's 86 findings / 18 checkable were **0.1.41 on the v0.1.19 tree** | `moonx riantr/LunaFlow@latest . --funnel --metrics` |
| 19 | **Markdown format** | a durable memory written as a document: **13** new tests (9 codec, 4 file-level), **two mutants killed**, a hand-written document **byte-identical** after a read, and a consumer of the published **0.1.20** opens, writes, reopens by name and reads back | `node qa/api.mjs`, `moon test` |
| 20 | **Version ring** | a note that is rewritten keeps what it said before: **26** new tests — **6** for the ring itself, **9** for the document and the store, **11** for the CLI's quoted key and its `versions` command; **six mutants killed** (the inverted rule turns **7** tests red, the writer without the version sections **3**, the reader without them **3**, the silent drop **1**, the greedy quote **1**, the missing line-break check **2**); the document's id moved to **markdown-2**, and a consumer of the published **0.1.21** rewrites a note, reopens the file and reads the old value back out of it | `node qa/api.mjs`, `moon test` |
| 21 | **Branches** | a fork is a full copy at the fork point, and the two lines do not share their entries: **30** new tests — **22** for the branch model, **3** at the command seam, **4** for the durable store's refusals and **1** for the markdown reader; **fourteen mutants killed**, and two of them **found a test that was measuring something other than what it said** (the root's name was being refused by the taken-name check, so the explicit root check was redundant and was removed; the branch's capacity was expected to be refused where the tier evicts); the language's `mut`-field copy semantics were **measured** before the model was written; the CLI grew `fork`/`branch`/`branches`, and the durable binary, the store's `flush`, `DurableScope::act`, `DurableScope::clear` and `DurableMemory::reload` all **refuse** a branch rather than flatten it into a file. The loop also found and fixed a **published defect**: the markdown reader could not read a document whose manual clock stood at zero, which is exactly what `cmd/memory_db --manual-clock` writes | `node qa/api.mjs`, `moon test` |
| 22 | **Peer SAST — LunaShield** | `riantr/LunaShield@0.4.15` over the tree with `README.mbt.md` excluded: **96** files / **1 436 774** bytes (80 `.mbt`, 15 `.mjs`, 1 `.json`) — **0 raw hits, 0 findings, 0 warnings**, in the default mode, `--taint report` and `--taint strict`; **1682** skipped — 1610 ignored (the `.repos` dependency snapshot, `dist/`, the excluded README), 72 unregistered language; **9 of the 11 MoonBit rules** made to fire on planted probes (MB006 and MB009 not exercised); the root scan **without** the exclusion **traps** in the published artifact (`RuntimeError: unreachable`, exit 1) — the tool's literate `.mbt.md` reader indexes UTF-16 code units and unwraps, and this README holds one non-BMP character (`🍎`, U+1F34E); the README scanned separately with that character substituted: 1 file, **0** findings, though all 17 of its MoonBit fences are display-only (`moonbit nocheck`), so that zero is not code coverage | `moonx riantr/LunaShield@latest . --ignore README.mbt.md --format console,json --out <dir>` |

---

## The branch loop (released in 0.1.22)

The **branches** — the parent edge and the branch-as-environment-state — ship
in **0.1.22**. The whole of it is in [`LOOP12.md`](LOOP12.md); what belongs in
the QA record is the part that is about *how* it was built rather than what it
does.

**The language's copy semantics were measured before the model was written.**
A `Memory` is a value, and a branch holds one, so everything rests on what a
`mut` field does when its struct is copied. A throwaway probe — deleted once it
had answered — established that a `mut` field is a **shared cell**, that a `Map`
field is shared by reference, and that assigning or clearing a `Map` through a
copy is seen by the original. The last two are what make the branch switch work
at all.

**Fourteen mutants, fourteen reds** — and the eighth one earned its place. Accepting the
root's own name as a fork target **did not** turn the test red: `fork("main")`
was already being refused by the *taken-name* check, because the root is in the
registry from the start. So the explicit root-name check was **removed** rather
than kept — it was a line no mutation could tell apart from the code around it,
and the test now says what is actually true (*the root's name is the root's
own*).

**The public surface grew by 11 symbols and no signature moved.** The audit's
rule **A4.2** says a public symbol referenced only by the module's own tests is
a finding, so the branch API had to be reachable from production code: the
command layer grew `fork`, `branch` and `branches`, and every one of the eleven
new symbols is used there. **0 findings**, no waiver needed.

**A file carries one environment, so a durable store refuses a branch.** The
refusal is in the library's **four** places, and `flush` is the one that
matters: it is the chokepoint every write to the file goes through, so a new
way of writing inherits the refusal rather than having to remember it.
`DurableScope::act` refuses **before** the memory is touched,
`DurableScope::clear` refuses too, `DurableMemory::reload` refuses reading the
file back into a branch, and `cmd/memory_db` refuses the branch commands. A
branch written into the file would come back as a plain set of entries with
the edge to its parent lost, and the refusal happens while the branch is still
whole.

**One line is uncovered, and it is reported rather than dressed up.**
`branch.mbt`'s `save_current` has a `None` arm for the case where the branch the
memory says it is in is not in the registry. That cannot happen — the root is
there from the start, and `switch_branch` only ever sets the current name to
one it has found — so the arm is kept rather than turned into a crash, and it
is named here instead of being left to look like coverage that means something.

**The performance rows were not re-measured, and what was measured instead.**
The machine was at **57–88 %** load for both attempts — the desktop app and the
agent itself are the load — so the numbers `node qa/perf.mjs` produced are a
fact about the machine rather than about the program. An exponent fitted over a
busy machine is not comparable with one fitted over a quiet one, and the
harness says so itself: *a process that starts up in 35 ms says more about the
machine than about the program*. Rows **13** and **14** therefore keep the
**0.1.21 record**, which was measured on a quiet machine, and are marked as
**not re-measured this round** rather than overwritten with figures this
machine cannot produce.

What Loop 3 added to the measured path was measured instead, because that is
the only performance question this increment raises:

| what | how | the number |
|---|---|---|
| the refusal on a file write | the same comparison **10⁸** times, against an empty loop | **2–5 ns** per call, median **3 ns** |
| the branch model's cost on the whole write path | the tree from before the branch model (**e37eaa5**) against this one, **interleaved**, **6** rounds of **255** puts each | **not resolved** — one side ran **2410–6524 ms** and the other **3215–5623 ms**: a spread wider than the distance between the medians, and the side carrying more work measured faster |
| the cost of building a memory | the same probe in both trees, **4** rounds with the order of the two sides alternating, **10⁶** constructions each | **not resolved** — the tree *without* the registry measured **411–415 ns** against **333–348 ns** *with* it, and the order alternating does not change the sign. The sign is impossible for the code — the tree with the registry does strictly more work — so the difference belongs to the two builds and is **not attributable** to the branch model |

Two of the three are negative results, and they are reported as such: a
measurement that cannot separate the two things it was asked to separate is a
measurement of neither. What the branch model adds to the write path is
**structurally** one field read and one string comparison per file write, and
one map with one entry per memory built; the only one of those the machine
could resolve is the comparison, at **3 ns** — more than **six orders of
magnitude** below the **12–22 ms** a put costs on this machine.

---

## The LunaShield sweep (2026-12-16, against the 0.1.22 tree)

**What was asked and what came back.** `moonx riantr/LunaShield@latest` —
resolved to **0.4.15** — was run over the repository root. The default run does
**not** finish: it traps in the published artifact (`RuntimeError: unreachable`,
exit 1) and prints no report. The trap is in the tool, not in the tree, and it
was bisected to one character in one file.

**The trap: a non-BMP character in a literate file.** The bisection found the
same property in every tree that traps and in no tree that passes: `.mbt.md`
files. `_build/wasm-gc` traps while `_build/wasm` (416 files, 60 scanned) passes;
`_build/wasm-gc/release/format` traps while its `src` (68 scanned) and `cmd` (8
scanned) subdirectories each pass; and a directory holding only `README.mbt.md`
traps. A synthetic `.mbt.md` with a live fence passes, so the trigger is content.
`README.mbt.md` holds exactly **one** non-BMP character — `🍎` (U+1F34E) in a
sentence about code units — and replacing it makes the directory pass. A minimal
probe fixes the shape: a `.mbt.md` with `🍎` on a prose line, inside a fence, in
a fence's info string, or after a fence all trap; the same file with CJK (BMP)
prose passes. In `libs/source-file/literate.mbt` the literate reader indexes the
text by **UTF-16 code unit** and calls `.to_char().unwrap()`; a surrogate half
has no char and the unwrap panics. The sentence that trips it is the one that
says `String::length` counts code units — `苹果` is 2 and `🍎` is 2 — so the tool
fails on the very character its text is about.

**The workaround, and what it leaves out.** `--ignore README.mbt.md` lets the
whole-root scan finish: **1778** files discovered, **96** scanned, **1682**
skipped — **1610** ignored (the `.repos` dependency snapshot, `dist/`, the
excluded README) and **72** unregistered language — **1 436 774** bytes scanned,
**0 raw hits, 0 findings, 0 warnings**, exit 0, **10.0–15.1 s** over two runs
(the command as written, run from the repository root, reproduces the same
counts). The 96 are every tracked source file in a language the tool knows: 68
under `src/`, 17 under `qa/` (13 `.mjs`, 4 `.mbt` in the two nested modules), 8
under `cmd/`, `cli-smoke.mjs`, `gui-smoke.mjs` and `proton.project.json` — 80
`.mbt`, 15 `.mjs`, 1 `.json`. The same scan with `--taint report` and `--taint
strict` gives the same counts. The one file the workaround excludes,
`README.mbt.md`, was scanned separately as a copy with `🍎` replaced by one
ASCII character: 1 file, 135 454 bytes, **0** findings — and that zero covers no
code. All **17** of the file's MoonBit fences are `moonbit nocheck`, the
display-only form the tool blanks (`mbt check` and `moonbit check` are the live
ones, as the tool's own literate reader notes), so the sanitized copy scans to
nothing whether or not a fence held a finding; the `🍎` that traps the tool sits
in a prose line outside every fence. The trap is a property of the file's text,
not of its code. In the report the hand-excluded README is listed as
`README.mbt.md (ignored)` — the same reason a `.gitignore` match gets — so the
report alone does not say that an operator excluded it. An exclusion by
directory works too: on a temporary directory holding a trapping `.mbt.md`
under `sub/`, `--exclude sub` skips it (1 scanned, 1 skipped, exit 0) while the
same tree without the flag traps — the matcher is applied to files, so the walk
enters the directory and the matcher marks its files ignored before the
analyser sees them. `--shard 0/20` on `.mooncakes` scanned 66 files and reported
7 findings, which is the other way past a trapping file — by not giving it to
the run.

**Nine of the eleven MoonBit rules were made to fire.** A zero is only a
measurement if the rules can fire at all. Two planted probes (one via
`--source`, one a temporary directory) produced **9** findings from **9** raw
hits across 9 of the 11 MoonBit rules — MB001, MB002, MB003, MB004, MB005,
MB007, MB008, MB010, MB011 — so the grammar, the rule pack and the report path
all work on this tree's language. MB006 (TLS `verify=false`) and MB009 (HMAC
MD5) were not exercised. No JavaScript or JSON rule was planted: the 15 `.mjs`
files call `spawnSync` with argument arrays and constant paths, shapes the JS
rules (`eval`, `exec` concatenation, `new Function`, `readFile` with user input)
do not name.

**Two more ways a run says zero without having looked.** A **single file** given
as the target is not scanned at all — `discover` reads the path as a directory,
the read fails, and the console prints `0 scanned, 1 skipped` with exit 0 and no
error — so every per-file probe reports a clean file it never read. And the trap
exits **1**, the code the tool documents for "findings at or above `--fail-on`",
so a wrapper that reads exit 1 as "findings" cannot tell a crash from a hit
(with `--fail-on never` the trap still exits 1).

**What was revised here, and what was not.** Nothing in the code changed:
LunaShield named no finding in the tree. `README.mbt.md`'s `🍎` was **not**
removed — the sentence is correct and the defect is the tool's — and this row,
this section, the *What is not claimed* bullet and the reproduce line are the
record.

---

## The LunaFlow sweep (LunaFlow 0.1.50, against the 0.1.22 tree)

**What ran, and what it resolved to.** `moonx riantr/LunaFlow@latest` resolves
to **0.1.50** today — nine releases after the **0.1.41** that §14 recorded — and
was run over the repository root:

```sh
moonx riantr/LunaFlow@latest . --funnel --metrics --out <dir>
```

`--funnel` runs L1 → L2 → L3 with escalation; `--metrics` prints the adequacy
block. The same tree was then measured again under **0.1.41**, the version §14
used, so the two moves in the numbers are separable: what the tree did between
v0.1.19 and v0.1.22, and what the tool did between 0.1.41 and 0.1.50. The
command as printed was also re-run with an `--out` directory that did **not**
exist: the tool creates it, and the same **80** files / **1440** functions /
**126** findings come back.

**The ingestion.** **80** files — every `.mbt` in the module, including the two
nested modules' four files — **1440** functions of which **926** were entered
(64.3 %), the CFG pass covered **600** of them, **10 760** statements of which
**10 682** were understood (**99.2 %**, 78 unsupported), **851 579** trace
events over **146 808** steps, in **16** packages each with its own **400 000**
step budget, 13 taint sinks, level 3, **4 321 ms** inside the analyser and
**12.8 s** wall including process start and writing **16** trace files
(**134 187 431 bytes**). The metrics block printed **851 571** events before the traces
were written; the summary's **851 579** is the number the sidecar and the
traces were derived from.

**The findings.** **126** distinct rows — the metrics line's **269** is the
observation count *before* de-duplication across trials and layers, a
different quantity that the report's own §5.11 says must not be compared with
the distinct count:

| family | n | severity | verdict | method | what the row claims |
|---|---:|---|---|---|---|
| `BUDGET-EXCEEDED` | 52 | warning | unknown | dynamic | a function's own step budget ran out: **44** at `max_steps=2000`, **8** at `max_depth=6` |
| `INTEGER-OVERFLOW` | 31 | error | certain | L2-EVA | `±constant` on an `Int32` the interval domain does not bound |
| `TAINT-INDEX` | 19 | error | unknown | L2-abstract (10), dynamic+symbolic (9) | a parameter's value reaches an array index; **"no out-of-bounds access was witnessed"** is in the message |
| `INDEX-OOB` | 16 | error | certain | L2-EVA | the index interval is not contained in the length interval |
| `TAINT-INDEX-RANGE` | 4 | warning | unknown | dynamic+symbolic | a caller-supplied array with the index *assumed* in bounds |
| `UNREACHABLE` | 3 | info | certain | L2-abstract | a branch unreachable **for the abstract input set** |
| `NONE-DEREF` | 1 | error | certain | L2-EVA | an unwrap under a `!= None` neighbour |

Every row is accounted for, and **none is a defect**:

- **52 coverage gaps.** The per-function cap (`max_steps=2000`, `max_depth=6`)
  stops the interpreter inside large dispatch functions (`execute`, `run_stmt`,
  `filter_rows`, `eval_bool`, `plane_cells`, …). The package budget was *not*
  exhausted (`budget-spent=0`, `stopped-by=none`) — the headline prints only
  that budget, so a reader who took the 52 rows for "the analyser ran out of
  budget" would be describing a different budget from the one that ran out.
- **51 certain may-claims, each discharged at a named guard.** The evidence
  field is what makes this check possible: `index [0,0] vs length
  [0,2147483647]`, `result [-2147483647,2147483648]` — the model never
  narrowed the thing the code narrows. The **16** `INDEX-OOB` rows are **5**
  on an unconstrained index parameter whose only caller guards it
  (`words[0]` in `command`, after `run_command`'s empty check; `rows_from`'s
  `d[i]`/`y[i]`, both called with arrays the same size; `index_before`'s
  `keys[a]`/`keys[b]`; `sort_indices`' `idx[k]`, with `lo = 0` from its only
  call site), **5** where two lengths are compared to each other or to a
  computed value (`geometry_predicate`'s `args.length() != (if wants_two {2}
  else {1})`, `run_insert`'s `cols.length() != values.length()`, and the two
  test helpers' `assert_eq`), **3** an array whose length comes from a counted
  loop (`parse_coords_raw`'s four pushes, `slab_violations`' counts), **1**
  from arithmetic on a length (`join_body`'s `last = length - 1`), **1** from
  an excluded length (`branch_of`'s `== 1` early return), and **1** from a
  loop whose counter jumps by two across a `continue` (`take_format`). The
  **31** `INTEGER-OVERFLOW` rows are **29** additions of 1 or 2 to a value the
  same function first reads with `String::at`/`cu_at` — core's own
  documentation for `String::at` is "Panics if the index is out of bounds"
  (`lib/core/builtin/intrinsics.mbt`), so the panic is reached before the add
  can wrap, and for a string of length L ≤ 2³¹−1 an index `at` accepted is at
  most L−1 — and **2** on `sort_indices`' `hi - lo` / `lo + (hi - lo) / 2`,
  whose only call site passes `0` and `rows.length()`. The `NONE-DEREF` row
  sits directly under an `else if position_filter != None`.
- **23 taint rows are provenance, not defects.** `TAINT-INDEX`'s own message
  says no out-of-bounds access was witnessed; the sites are the parser's
  cursor (`p.toks[p.pos]`), `digit_at` (which guards with
  `position_in_bounds` and returns `NO_DIGIT` before the read), and similar
  field-through-parameter flows. `TAINT-INDEX-RANGE` is the dynamic layer
  assuming a caller-supplied array's index in bounds.
- **3 `UNREACHABLE` rows are statements about the abstract input set**, not
  about the code: `list_files`'s `else` (reachable with a real parse-error
  report) and `eval_in`'s `hit`/`saw_null` branches.

**No row is a dynamically witnessed counterexample.** The `witnessed` field
reads `static` on 51 rows and `no` on 75; there is no execution witness
anywhere in the run. That is the same verdict as §14 — no defect in the code —
but it is a weaker statement than "the tree is safe", and it is recorded as
the weaker statement.

**The guard probe: why a may-claim needs a falsifier.** A may-out-of-bounds
row is only interesting if the analysis would have stayed silent when the code
did guard. So a 15-function probe — one temp directory, `--level 2`, no
dependencies — was written and run, and the shapes the interval domain carries
and loses are now measured rather than assumed:

| the guard in the code | function in the probe | reported? |
|---|---|---|
| loop `while i < xs.length()`, counter from literal 0, step 1 | `loop_sum` | **no** |
| explicit `i < 0 \|\| i >= xs.length()` early return | `guarded_get` | **no** |
| literal equality `a.length() != 2` early return | `eq_len` | **no** |
| add under `if i < hi` | `inc_bounded` | **no** |
| add under an explicit range check | `inc_checked` | **no** |
| an index parameter with no guard in the function | `raw_get`, `tied_zip` | yes |
| a length excluded by `== 1`, then `words[1]` | `branch_name` | yes |
| `!= None` and then `unwrap()` | `opt_guard` | yes |
| an array built by a counted loop (4 pushes, then `a[3]`) | `counted_len` | yes |
| equality against a *parameter* | `eq_n` | yes |
| equality against a *computed value* | `eq_ternary` | yes |
| a loop counter that jumps by two across a `continue` | `step_two` | yes |
| `last = lines.length() - 1`, then a range walk | `last_from_len` | yes |
| `i + 1` on an unconstrained parameter | `inc` | yes |

15 functions, 15 findings (8 `INDEX-OOB`, 1 `NONE-DEREF`, 1
`INTEGER-OVERFLOW`, 2 `TAINT-INDEX`, 3 `TAINT-INDEX-RANGE`). The `reported?`
column is about the guard-shaped families — `INDEX-OOB`, `INTEGER-OVERFLOW`,
`NONE-DEREF`; the probe's five taint rows are separate, and one of them
(`TAINT-INDEX-RANGE.observed-in-range`, on `guarded_get`) is the dynamic layer
seeing the index land inside a modelled array — a different claim from a guard
failure. The domain is not blind, and the may-claims are precisely the guard
shapes it does not model — that is the falsifier for this section's triage.
Its source, condensed (each body was spelled over several lines in the file
the run used):

```moonbit
fn raw_get(xs : Array[Int32], i : Int32) -> Int32 { xs[i] }        // reported

fn loop_sum(xs : Array[Int32]) -> Int32 {                          // silent
  let mut s = 0
  let mut i = 0
  while i < xs.length() { s = s + xs[i]; i = i + 1 }
  s
}

fn guarded_get(xs : Array[Int32], i : Int32) -> Int32 {            // silent
  if i < 0 || i >= xs.length() { return -1 }
  xs[i]
}

fn tied_zip(a : Array[Int32], b : Array[Int32], i : Int32) -> Int32 {   // reported
  if a.length() != b.length() { return -1 }
  b[i]
}

fn inc(i : Int32) -> Int32 { i + 1 }                               // reported

fn inc_bounded(i : Int32, hi : Int32) -> Int32 {                   // silent
  if i < hi { i + 1 } else { hi }
}

fn inc_checked(i : Int32) -> Int32 {                               // silent
  if i < 0 || i >= 2147483647 { return i }
  i + 1
}

fn eq_len(a : Array[Int32]) -> Int32 {                             // silent
  if a.length() != 2 { return -1 }
  a[1]
}

fn branch_name(words : Array[String]) -> String {                  // reported
  if words.length() == 1 { return "" }
  if words.length() > 2 { return "" }
  words[1]
}

fn opt_guard(v : Int32?) -> Int32 {                                // reported (NONE-DEREF)
  if v != None { v.unwrap() } else { 0 }
}

fn counted_len() -> Int32 {                                        // reported
  let a : Array[Int32] = []
  let mut j = 0
  while j < 4 { a.push(j); j = j + 1 }
  a[3]
}

fn eq_n(a : Array[Int32], n : Int32) -> Int32 {                    // reported
  if a.length() != n { return -1 }
  a[0]
}

fn eq_ternary(a : Array[Int32], two : Bool) -> Int32 {             // reported
  if a.length() != (if two { 2 } else { 1 }) { return -1 }
  a[1]
}

fn step_two(argv : Array[String]) -> Int32 {                       // reported
  let mut n = 0
  let mut i = 0
  while i < argv.length() {
    if argv[i] == "--x" { i = i + 2; continue }
    n = n + argv[i].length()
    i = i + 1
  }
  n
}

fn last_from_len(lines : Array[String]) -> Int32 {                 // reported
  let mut last = lines.length() - 1
  while last >= 0 && lines[last] == "" { last = last - 1 }
  let mut n = 0
  let mut i = 0
  while i <= last { n = n + lines[i].length(); i = i + 1 }
  n
}
```

**The controlled comparison: what the tool moved, and what the tree moved.**
The same tree under 0.1.41 reports **90** findings, so:

| | v0.1.19 + 0.1.41 (§14) | 0.1.22 + 0.1.41 | 0.1.22 + 0.1.50 |
|---|---:|---:|---:|
| files / functions / statements | 75 / 1307 / 10 927 | 80 / 1440 / 11 951 | 80 / 1440 / 10 760 |
| unsupported statements | — | 1 765 | **78** |
| trace events / steps | 680 164 / 103 040 | 692 561 / 103 443 | 851 579 / 146 808 |
| taint sinks | 8 | 7 | 13 |
| findings | 86 | **90** | **126** |

The tree's move (v0.1.19 → 0.1.22: branches, +5 files, +133 functions) cost
**+4** findings at a constant tool version. The tool's nine releases, at a
constant tree, moved the count by **+36**: `BUDGET-EXCEEDED` +32,
`INTEGER-OVERFLOW` +31, `TAINT-INDEX-RANGE` +4, `TAINT-INDEX` +2,
`INDEX-OOB` −19, `UNREACHABLE` −1, and four families to zero (`DEAD-CODE` −6,
`RANGE-VIOLATION` −3, `DIVISION-BY-ZERO` −2, `INFINITE-LOOP` −2), with
unsupported statements falling 1 765 → 78. The two verification conditions of
§14 are the same two: **2 VCs proved, 0 failed, 0 unknown**, at 0.1.41 and at
0.1.50, `contracts_found = 1`.

**Three properties of the report that shaped this triage.** Recorded because
they are about the tool, not the tree:

- **The same epistemic object gets two verdict words.** An `INDEX-OOB` row says
  it "may be out of bounds on some inputs" and its verdict is **certain**
  (confidence 0.6); a `TAINT-INDEX` row says it "may reach" the same place and
  its verdict is **unknown** (confidence 0.6). A reader who maps *certain* to
  *real* counts 51 may-claims as errors — the two words describe the analysis,
  not the code.
- **`TAINT-INDEX` is `error` severity while its message says "no out-of-bounds
  access was witnessed".** Severity and evidence point the same run in two
  directions: 19 error rows are provenance facts.
- **The metrics block prints one budget and the rows come from another.** The
  headline says `step-budget=400000 … stopped-by=none`; 52 of the rows are the
  per-function `max_steps=2000` / `max_depth=6` caps, which the headline never
  names.

**What was revised here, and what was not.** Nothing in the code changed:
LunaFlow named no defect in the tree. No guard was added to please the
analyser — the guards that discharge the may-claims are the ones the code
already had. This row, this section, the *What is not claimed* bullet and the
reproduce line are the record.

---

## What this round changed

The 0.1.13 sweep closed on **75 API findings**, **22 integration edges of which 5
were crossed**, and a published artifact that still carried four HIGH checkpoint
defects. This round is the revision: the findings that were defects are fixed, the
findings that were questions are answered, and the audit tools grew the rules that
hold the answers in place.

### 1. A caller could hand-build a `Lattice` that disagrees with itself — 6 → 0

The API audit's rule **A3.1** reports a public function that takes a value whose
public fields it does not check. `Lattice` had eight public fields, so a caller
could build one by hand and `new_db` would trust all of it: `stride_y = 0` divides
by zero, a `last_position` past the end makes `new_db` try to allocate a billion
cells, and a position lookup can miss.

The fix is not a check inside `new_db` — it is making the inconsistent lattice
**unrepresentable**:

- `Lattice`'s eight fields are `priv`. The only way to obtain one is
  `lattice_of(side)`, which refuses a side it cannot address.
- Five public accessors carry what the fields used to: `side()`, `total()`,
  `first_position()`, `last_position()`, `max_digit()`.
- Every call site now reads the lattice through an accessor: **22** reads in
  production code across 5 packages, and 124 more in the test suite.

The rule did not get weaker. It still reads the public fields of a public struct and
asks whether an entry point trusts them — but there is nothing left for a caller to
hand it, and the audit's own field collector does not see a private field as public.
**6 → 0.**

### 2. 59 public symbols that nothing held in place — 59 → 0

- **A4.1 (25)** — a public symbol nothing else in the module references.
- **A4.2 (34)** — a public symbol only the module's own tests reference.

Three separate causes, and the third is the one worth the most.

**(a) The last two value types still showed their fields.** `Entry` and `Hit` were
the only value types in the module left with public fields — 12 and 6 of them. Both
are now opaque, with 9 new public accessors on `Entry` (`scope`, `key`, `value`,
`added_at`, `deadline`, `window_ms`, `sliding`, `last_seen`, `hits`) and 6 on
`Hit`. `Entry`'s other four accessors (`importance`, `metadata`, `pinned`, `kind`)
already existed; the struct now has one accessor for every field it has.

**(b) Other packages were reading those fields.** 28 reads in production code
across 5 packages now go through the accessors: `tesseract_memory_db` 11,
`tesseract_memory_cli` 10, `tesseract_memory_index` 5, `tesseract_memory` 2.

**(c) The library was reading its own values through the back door, and had
started duplicating what its accessors already said.** This is where the audit
found a real bug rather than a style problem:

| the duplication | what it cost |
|---|---|
| `parse_session` wrote the CLI's default options out **twice** | two spellings of one set of defaults, which had already drifted — the parser now starts from `default_options()` |
| `Ttl::is_valid` re-derived what `is_never()` says | two answers to "does this entry ever expire" |
| `Ttl::deadline` re-derived what `is_sliding()` says | two answers to "does a read push the deadline" |
| `Memory::pick_victim` re-derived `idle_ms` | the clock was read inside the loop instead of once |
| `new_logger` re-derived the logger's own clock | — |
| `TesseractLogger::add` re-derived its own count | — |
| `Tesseract::in_transaction` was re-implemented as a private copy | **7** private copies inside `txn.mbt` |
| `cell_count` was re-derived in the DGP package | — |
| six struct literals in `tesseract_sa` bypassed constructors that already existed | `RunSummary`, `Finding`, `UnparsedGroup`, `ByKind`, `ScanReport`, `FileResult` |

**A4.1 → 0, A4.2 → 0.** The 31 symbols the library deliberately does not call
itself — `all_slabs`, `fixed_clock`, `neighbours`, `solve_lattice` and the rest —
are a *caller's* API, and the library has no business calling them. They are
recorded in the audit's per-item waiver list, each with the reason it exists, and a
waiver that no longer matches anything in the module is now reported as **A5.1**.

### 3. Six library edges were crossed only from outside the package — 5 → 11

Every library-to-library edge is now crossed by a test that names both packages.
The six that were not are closed:

| the edge | what crosses it now |
|---|---|
| `memory_cli → tesseract`, `memory_cli → tesseract_memory` | `src/tesseract_memory_cli/cli_test.mbt` — **new**; the package had no test file at all and sat at **0 %** coverage, and it is now at **15.6 %** |
| `memory_db → tesseract`, `memory_db → tesseract_sqlite` | `src/tesseract_memory_db/store_test.mbt` reads the checkpoint back through `@tesseract_sqlite.load` into a core lattice |
| `memory_index → tesseract` | `src/tesseract_memory_index/index_test.mbt` asserts the core's folding and ordering against the runtime's length-first `String::compare` |
| `tesseract_sa → tesseract` | `src/tesseract_sa/sa_test.mbt` asserts a finding's numbers against what the core reads out of the line |

The 11 `cmd/*` edges are crossed from outside the package instead — the
command-line smoke suite and the Gherkin features drive those binaries as real
processes, which is a stronger crossing than a test in the same package.

### 4. The error vocabulary — recorded as a decision, not churned into the surface

**A2.1 (8)** and **A2.2 (2)** report a package that mixes `Result[..., String]`
with a structured error, or that reports every failure as prose. The audit measures
a *shape*, not whether the shape is right.

Every current caller of the eight prose-error functions shows the failure to a
person, and none of them branches on it. Unifying them is a change to **eight
published signatures, ~86 call sites and the README's error table** — so it is
planned as **its own release** rather than folded into the release that already
breaks the surface for the opaque value types. One breaking change per release is
legible; two unrelated ones are not.

Each of the ten findings is now recorded in the audit's per-item waiver list with
that reason, and the audit prints them on every run. **A2.1 → 0, A2.2 → 0.**

### 5. The audit tools grew three rules, and every one of them was mutation-proven

A green rule proves nothing until it has been made to fail. Each of these was
broken on purpose, seen to go red, and reverted:

| the mutation | what it produced |
|---|---|
| a typo in one A4 waiver key | A4.2 = **2**, A4.3 = **1** |
| `logical_clock()` removed from `new_logger` | A4.2 = **1** |
| the last `pad_left` reference removed | A4.1 = **1** |

### 6. The end-to-end map counted its own definition as a check

`qa/e2e.mjs` counted the occurrences of `check(` in the smoke suites, which
included the `function check(` definition and the word `check(` inside a failure
message — **105** and **47** where the suites ran **103** and **45**. The count now
matches the calls, and the tool's own header comment no longer quotes the numbers
of a previous round.

### 7. The release failed, and the audit was measuring a version that had moved on

The v0.1.14 publish run failed in **15 seconds**, at the step that asserts there
is exactly one module to publish: it found **three**. There was one before the QA
sweep and there are three now, because `qa/fuzz` and `qa/contract_probe` are
nested modules with their own `moon.mod`, and the QA sweep added them *after*
v0.1.13 was tagged.

The guard was right to fire — a second module in the tree is exactly what it is
there to catch — so it was taught about `qa/`, where every file is a test fixture
with its own gate, and it still fails loudly about a module anywhere else. The
release was then re-run against the same tag: **published, and the GitHub Release
is live.**

Three more things turned up while the round was closing, and all three were
defects in the *measurement*, not in the module:

- **The audit measured a version that no longer existed.** `qa/contract.mjs` carried
  its own copy of the published version (`0.1.13`) while the probe module had
  already been moved to `0.1.14` — so the audit compared the tree against the last
  release and reported a drift of 2 removed and 15 added symbols that had already
  shipped. The version is now read out of the **probe module's own pin**, so the
  two cannot disagree: there is one place to bump.
- **The audit did not recognise a refusal that came earlier.** C2.6 asked whether
  the probe printed `reload_err` — the fact a build emits when it refuses at the
  *reload*. A build that refuses the bad file at the *open* never reaches the
  reload, so the refusal happened and the audit called it a failure. The check now
  asks whether the probe refused at all, and says where.
- **The probe inherited the last run's file.** The probe's files live in a
  directory that survives the run, and a checkpoint left with a rewritten header
  cannot be opened — so the run after a failed one reported the *previous* run's
  corruption as its own result. Every probe file is removed before it is written
  now.

And one thing the probe was not measuring at all: it opened the *bad* file and
then reloaded it, so on a build that refuses early it was measuring the open
twice and the reload never. The probe now opens the **good** file, corrupts it
afterwards, reads the corruption back to be sure it took, and then reloads — which
is the only order that reaches the reload on a build that refuses at the open. It
also asserts that the store kept what it held when the reload was refused.

Both ends of that are proven by mutation:

| the probe against | the result |
|---|---|
| the published **0.1.15** | **9 / 9 pass** — the reload is refused, the store keeps its 2 entries, and every accessor returns the number the contract names |
| the published **0.1.13**, the 8-test probe of the refusals alone | **4 / 8 fail**, including *"a reload of a checkpoint with an unknown version was accepted"* |
| the published **0.1.13**, with the accessor test added | the module **does not compile** — *"Type `Lattice` has no method `side`"* — because 0.1.13 has no accessors at all |

The last row is the probe reporting the release from the other side: 0.1.14
added the accessors, and a consumer that had them must have had 0.1.13 or
earlier.

### 8. The published surface was advertised but never called

0.1.14 is a release whose whole content is a set of **accessors**: `Lattice`,
`Entry` and `Hit` became opaque, and the published surface grew one accessor
per field. The contract audit compared the registry's index with the tree, which
proves the index *advertises* the right names — and says nothing about whether
a consumer can **call** them. An accessor the index names and the package does
not have breaks the consumer's build; one that returns the wrong value breaks
it quietly.

Nothing in the tree exercised the published accessors, because the probes read
the *checkpoint* format and the fuzz suite builds a default lattice without
reading its shape. So the release's headline change had never been run by a
consumer.

The probe now does it, against the published package:

| the check | what it asserts |
|---|---|
| **C1b** — the published surface, *called* | `lattice_of(4)` gives `side() = 4`, `total() = 256`, `first_position() = 1`, `last_position() = 256`, `max_digit() = 4`; a `put` gives `scope() = "default"`, `key()`, `value()`, `hits() = 0`, `sliding() = false` |

Three mutations, three failures:

| the mutation | what it produced |
|---|---|
| the probe's expected side changed to 5 | the probe failed: `4 != 5` |
| the probe pinned **0.1.13** | the probe **did not compile** — *"Type `Lattice` has no method `side`"* — because 0.1.13 has no accessors at all. The probe is reading the published package, not the tree. |
| the probe printed a wrong `lattice_side` | the audit reported `FAIL [C1b] (published 0.1.14) … wrong: lattice_side=999 (expected 4)` and recorded a **HIGH** published finding |

The audit's C1b failure is reported in the **published** scope and does not fail
the tree's exit code, which is the audit's own rule: the exit code means *the
tree has a defect*, and a published artifact is not the tree. The probe now
runs **once** and both checks read its facts — it is a nested module, so a run
is a build against the published package and is not cheap.

### 9. Two nested modules were never gated at all

`qa/fuzz` and `qa/contract_probe` have their own `moon.mod`, so the root
module's `moon fmt --check` and `moon check` **never see them**. Both had been
unformatted for as long as they existed: the probe module's files and the fuzz
module's files were both written by hand and never run through `moon fmt`.

The fuzz module's formatter pass is not cosmetic. It reflowed the statement
vocabulary and the mutation templates onto the toolchain's own line width, and
it normalised one signature from `Int` to `Int32` — the same type under a
different spelling, which is the kind of thing a formatter settles and a human
reviewer never notices.

The house gate now gates the nested modules too, and `AGENTS.md` says so. The
two of them are also the only places in the repository that build against the
**published** package rather than the tree, so their tests are the only ones
that can see a release breaking a consumer.

### 10. The logo, the license, and a README that reads like the sibling's

0.1.15 is the release that carries no behaviour change, which makes it the
release where a mistake is easiest to make and hardest to see: a logo that
does not render, a license the registry still reports as the old one, and a
README that describes a version the registry does not carry.

- **The logo renders.** `tesseract.png` (438×438, 139 932 bytes) is what the
  README shows; `tesseract_Logo.png` (1024×1024, 954 185 bytes) is the same
  artwork at full size. The registry publishes both at
  `https://assets.mooncakes.io/source/riantr/tesseract@0.1.15/<file>`, and the
  docs page rewrites the README's relative path to that URL — measured on the
  rendered page, not assumed from the source:
  `<img src="https://assets.mooncakes.io/source/riantr/tesseract@0.1.15/tesseract.png" alt="tesseract">`.
- **The license is MIT, and only in this version.** `moon.mod`'s `license`
  field is published metadata, so the registry's record for **0.1.14 still
  says `"license": "Apache-2.0"`** and the record for 0.1.15 says `"MIT"`. A
  consumer that reads the license off the registry has to read it off the
  version it actually depends on, which is why the README says so explicitly.
- **The surface did not move.** 523 published symbols matched, 15 interface
  files identical, 0 differing, 0 drift, and the probe passes 9 of 9 against
  the published 0.1.15 — so the release that changed the documentation and the
  license changed nothing a consumer's code has to compile against.
- **The probes were repointed, and the audit followed them.** Both nested
  modules pinned 0.1.14, so the contract audit was still measuring the
  previous release: the run right after the publish reported
  `[C1.7] (MEDIUM) the registry's latest version is 0.1.15, not the 0.1.14 this
  check reads`. Repointing `qa/contract_probe/moon.mod` and `qa/fuzz/moon.mod`
  and re-running took it back to 0 findings in the tree and 3 standing
  registry-index findings in the artifact — the same 3 that 0.1.14 had.

One correction the README carried and the release did not: the "Running it"
section claimed `moon test # 401 tests` while the suite has 422. It had been
right once and was left behind when the count moved.

### 11. The tree stopped building on the toolchain it was measured on

This is the defect behind 0.1.16, and it is the one no check in the tree was
looking for: **a published version that does not compile.**

`src/tesseract_memory_db` wrote `Map[String, @builtin.Json]` in fifteen places.
The toolchain moved `Json` out of `builtin` and into `moonbitlang/core/json`, so
on `moon 0.1.20261102` every one of those is *"The type @builtin.Json is
undefined"* and the package does not type-check at all — fifteen `[4032]` errors
and no build. The probe reproduced it **from the registry rather than from the
tree**, which is the only way this class of defect is visible: it pinned the
published 0.1.15 and failed identically, so the artifact a consumer was getting
could not be compiled by any toolchain at or after that move.

The gate could not see it, and that is the part worth recording. Every check the
release workflow runs is against the **working tree**, whose dependency pins are
its own, and it runs a subset of the house gate: `fmt --check`, `wasm`, `js`,
`test --target wasm` and `build --target wasm` — no `native`, no `wasm-gc`, and
neither nested module. So of the sixteen dimensions here, the two that build the
**published** package are the two the release never runs. `qa/fuzz` and
`qa/contract_probe` are in `AGENTS.md`'s gate precisely because they are the only
places that build what a consumer gets, and the awkward part is unavoidable: a
probe of the published artifact cannot pass before the release it is probing
exists.

Three things were fixed, and only the third moves the surface:

| the change | the sites |
|---|---|
| `@builtin.Json` → `@json.Json` | 15, all in `src/tesseract_memory_db/format.mbt` |
| `} derive(...)` → `#derive(...)` above the declaration | 42, across 10 files |
| `pub extend T with Eq::{…}` and `Debug::{to_repr}` for the two report types that relied on the deprecated promotion | 2 types, 6 methods |

The second is the toolchain's own migration, and `moon fmt` performs it — which is
why it could not be dealt with by leaving the old spelling alone: the tree's
`moon fmt --check` was already red on it before anything was edited, and
`[0027] deprecated_syntax` under `--deny-warn` is a red gate whether or not the
code works.

The third was found while doing the second. `LoadReport` and `RebuildReport`
reached `equal`, `not_equal` and `to_repr` only through
`[0079] implicit_impl_as_method`, a promotion the toolchain says it will remove,
and `src/tesseract_sqlite/moon.pkg` and `src/tesseract_memory_index/moon.pkg`
silenced the warning with `warnings = "-79"` rather than saying where the methods
should live. Both now say it. **This is additive**: those six methods were not in
the 0.1.15 interface. A method-by-method diff of the regenerated `.mbti` files
against a snapshot taken before the migration shows **0 lost, 6 added**, and the
only other difference is the toolchain's own rendering — `json_to_sql` and
`json_walk` spell their argument `@json.Json` where they used to spell it `Json`,
the same type.

#### The audit that had to be fixed first

`node qa/api.mjs` went from **0 findings** to **54** the moment the source moved
from the trailing `} derive(...)` to the leading `#derive(...)`, and all 54 were
wrong. The parser reads the interface files, skipped every line beginning with
`#`, and looked for the derive clause on the closing brace — so a prefix attribute
was invisible and the 54 methods the compiler generates looked like public symbols
that nothing in the module references.

It now holds a leading `#derive(...)` until the declaration it belongs to, and
accepts the trailing spelling too, because the interface files of a published
version were rendered by whichever toolchain built it. The count it reports is now
**54 symbols attributed to a derive** — the same 54 the broken parser had
misfiled, which is the control that shows the attribution is live rather than
silently zero. A fix that made the finding disappear without moving that count
would have been indistinguishable from a fix that made the parser stop reading
derives at all.

One thing was **not** covered by the source change: the probe had the same defect
one line deep. `qa/contract_probe/probe.mbt` assembled a header with
`@builtin.Json::Object(obj)`, so the module whose entire purpose is to check the
published package failed for the same reason the package did — and it could not
say so until 0.1.16 existed, because before that it never got as far as that line.
That is the shape of this class of defect: the tool that would have caught it was
carrying the same bug.

`node qa/contract.mjs` also reported `SKIP` for the three checks that read the
published artifact, and then closed with *"the working tree is clean"*, which reads
as verification. The summary now carries the skip count and says the skipped
checks are not part of that claim. After the publish that run is **0 skipped**:
**531** published symbols matched and **0** mismatched, **15** interface files
identical and **0** differing, the probe **9 of 9**, and 3 standing findings about
the registry's index rather than about the code — the same 3 every release carries.

### 12. A durable memory held 255 entries — 255 → 9999

The checkpoint lattice was fixed at **side 4**: 255 entries, one cell for the
header and one per entry. The capacity was checked against it at `open`, so a
store opened with room for a large run was refused before the file was touched —
`Config::with_capacity(5000)` failed with *"a durable memory holds at most 255
entries"*.

The number was not a guess. It was chosen so that a checkpoint written by a store
with a large capacity stayed readable by a store with a small one. That guarantee
is what capped the tier, and keeping it exactly is the thing that cannot be done:
a fixed side cannot be both 255 and enough.

- **The side is chosen from the live entry count and recorded in the file**, in
  the `sudoku_meta` table the adapter already keeps the cursor in. Up to 255
  entries the side stays 4, so a small store writes **exactly** the file it wrote
  before and 0.1.16 still reads it. Past 255 the side steps up, to side 10.
- **The reader sizes its lattice from that row before it reads the cells**,
  because a position only means something relative to a lattice. A file that
  records no side is a side-4 file, which is what every earlier one was. A file on
  a lattice **larger** than this build addresses is refused by name.
- **The guarantee becomes the honest version of itself**: a checkpoint is
  readable by any build whose largest side is at least its own.
- **Three silent losses became errors.** `load` counts the rows it cannot place
  in `LoadReport::rejected`, and the durable store read `loaded` and dropped the
  count — so a file whose cells did not fit its own lattice came back as a shorter
  store that reported success. `new_checkpoint_lattice` fell back to the
  3-per-axis lattice — 79 entries — if `lattice_of` failed. And `insert_cell`
  ignored the store's answer, which is the only way a cell write is refused, so a
  checkpoint could be written missing its tail and still reported as written.
  None of the three can fire for a well-formed side-4 store, which is exactly why
  none of them had been noticed.

**The measured cost, and it is why the ceiling is 10 and not 200:** a checkpoint
is rewritten **in full** on every write, and the lattice is one flat array of
`side^4` cells. Measured on this tree: the sustained-put curve keeps its
exponent of **1.15** past the old ceiling (7.68 → 14.76 ms per put over 50 → 400
puts), and a command against a store of N entries costs one whole checkpoint
write — **55 ms** at 50 entries, **95 ms** at 255, **602 ms** at 1000. So raising
the ceiling did not make a put cheap; it made a store that can hold a run
possible at all. A caller filling thousands of entries writes through
`memory()` and checkpoints once, which is what the thousand-entry round trip in
the test suite does. More than this, or a cheap put at that size, wants storage
that is not one flat array.

---

### 13. The GUI smoke suite could not fail

`gui-smoke.mjs` ended in a `finally` that killed the app and then called
`process.exit(failures === 0 ? 0 : 1)`. When the window failed to start, the
`try` body threw *"no DevTools endpoint appeared"*, the `finally` ran before that
error could reach the `catch`, and `process.exit(0)` ended the process first: the
suite printed **no check at all** and reported success. `failures === 0` is
vacuously true when zero checks run, so the verdict rested on nothing.

It was found by accident. Proton was upgraded from 0.6.0 to 0.7.0 as one of six
dependency bumps and the window stopped launching, yet `node gui-smoke.mjs`
exited **0** — the only evidence was the child's own log line that the gate
script happens to echo. Two defects, one hiding the other:

- **The window was really broken.** proton 0.7.0 needs `proton_cli` 0.7.0. With
  the installed 0.5.1 the app prints

  ```
  package.platforms has moved to root platforms.<platform>.package;
  arrays now replace shared values
  ```

  and exits 1 with no page ever loading — while `proton_cli doctor` reports
  *"0 errors, 0 warnings"*, because the schema it validates is its own, older
  one. Pinning the library back to 0.6.0 restored it; so does
  `moon install moonbit-community/proton_cli@0.7.0`, which is the version taken,
  and `proton.project.json` needed no change. The README claimed an older CLI
  *"still works — it resolves the same CEF build"*; that is measured false and
  the paragraph now records the failure instead.
- **The harness now fails honestly.** The wait loop watches the child's exit
  code and throws with its last 15 output lines instead of sitting out the full
  two minutes; `finally` no longer exits the process; and the verdict requires
  `checks > 0`, so a suite that runs nothing cannot pass. Verified by running it
  against the broken pair: exit **2** with the app's own message, where it had
  printed nothing and exited **0**. Against the fixed pair it is exit **0**,
  **45** checks, all passing.

The lesson is the same one the performance harness taught earlier in this round:
a tool that reports on a process which never ran is not reporting.

---

### 14. Two analysers, 138 findings, and one real defect hiding behind eleven false ones

This round was QA'd by the two published analysers rather than by the
in-tree tools, and the headline is not the finding count:

| analyser | what it reported |
|---|---|
| `riantr/moonbit_static_analysis@0.6.0` | 91 files, **81 understood (89.0 %)**, **actionable = 0**, 651 notices, 9 withheld |
| `riantr/LunaFlow@0.1.40` (`--funnel`) | 75 files, 1307 functions, 10 927 statements, **680 164** trace events, 103 040 steps, 60 taint sinks, level 3, **138 findings** |

**The static analyser found no defect in the code.** Its 651 notices are all
scope limits — a test, struct, extend, const or enum declaration it does not
analyse — and its 10 partly-read files are one blind spot: the parser cannot
read a **tuple pattern in a `for` header**, and this package has 38 of them
(`for (key, _) in self.pairs`). That is the analyser's parser, not this code;
the code compiles and is covered.

One finding needed a second look before it could be called anything. The first
scan reported `undefined function '@async.Mutex::Mutex'` (MSA-002) — but
`moonbitlang/async@0.22.7`'s own `pkg.generated.mbti` declares
`pub fn Mutex::Mutex() -> Self`, and the code compiles. The cause was the
analyser not indexing the fetched dependencies: re-run with
`--extern-iface-dir .repos`, the interface index goes from 64 types to **450**
and the finding **disappears**. A finding that a flag removes was never a
finding in the code.

**LunaFlow's 138 findings are 138 rows in four buckets, and one of them was
real.** By rule: `TAINT-INDEX` 37, `TAINT-INDEX-RANGE` 32, `INDEX-OOB` 31,
`BUDGET-EXCEEDED` 20, `DEAD-CODE` 6, `UNREACHABLE` 4, `RANGE-VIOLATION` 3,
`DIVISION-BY-ZERO` 2, `INFINITE-LOOP` 2, `NONE-DEREF` 1. The taint and index
families are the analyser saying *"this index expression is not provably in
range"*, which is a statement about the analyser; `BUDGET-EXCEEDED` says the
scan hit its own step budget. The other **18** were each checked against the
source, and **all 18 are false positives** — with the reasons measured, not
argued:

| the finding | the check | the verdict |
|---|---|---|
| `DEAD-CODE` ×6 — "statement is unreachable after an unconditional exit" | the six flagged lines are the **argument expressions of a `return`**, which are evaluated *before* the exit | false. Run against the CLI: `SELECT … WHERE line(1, 7)` prints **`Axis must be 0..3, got 7`** — the very string the analyser called dead |
| `DEAD-CODE` ×3 in `lattice.mbt` | same shape, on `plane_through`'s message | false. A probe against the **published 0.1.17** — the version that was published when the analyser ran — prints `Axis must be 0..3, got 0 and 9` |
| `UNREACHABLE` — "the then-branch is unreachable", evidence `hit` (`exec.mbt:676`) | `hit` is set inside a `for` body and a nested `if` in a `match` arm | false. Insert a row, then `WHERE 'a' IN ('x','a')` returns **1 record** — the branch was taken |
| `UNREACHABLE` — the else-branch, evidence `saw_null` (`exec.mbt:682`) | the same loop | false. `WHERE NOT ('z' IN ('x','y'))` returns **1 record** (the else branch) and `WHERE NOT ('z' IN ('x', NULL))` returns **0** (the `saw_null` branch). Both are live |
| `UNREACHABLE` — `apply_columns`, evidence `wanted.length()==0 && derived.length()==0` (`exec.mbt:1681`) | the column list is non-empty for a named-column query | false. `SELECT key, value FROM tesseract` returns the row |
| `UNREACHABLE` — `cmd/sa/main.mbt:187`, evidence `partial == 0` | `partial` is a counter incremented inside a `for` | false. The analyser does not carry the counter out of the loop |
| `INFINITE-LOOP` ×2 (`parser.mbt:461`, `488`) | "the loop condition is true for the whole abstract input set and **has no break**" | false. `while true { match add_op(p) { Some(op) => …, None => break } }` — the break is ten lines below, and the parser has **30** tests |
| `NONE-DEREF` (`db.mbt:706`) | `} else if position_filter != None { let p = position_filter.unwrap()` | false. The guard is the line above, and the parameter is never reassigned |
| `DIVISION-BY-ZERO` ×2 (`clock.mbt:137-138`) | `floor_div` divides by `b` with no check | **true of the function, unreachable in fact**: it is private, and its two callers pass the constants `86400000` and `146097` |
| `RANGE-VIOLATION` ×3 (`tesseract_dgp/record_test.mbt`) | `assert_true(g.d == w.d)` — "assertion may fail on some inputs" | not a defect. This is a test asserting a seeded round trip is bit-exact, and `encode` refuses NaN and both infinities |

So: **eighteen findings, eighteen false positives, and one real defect — and the
real defect was not among them.** It was found by running the analysers at
all, because the second one *ran*: it is what exposed the broken dependency
set.

### 15. The published 0.1.17 does not build — the gate had been green on a stale tree

`moon check --target native --deny-warn` failed on the tree that had just been
released, with **1 × [4036]** in `sqlite3`'s `stmt.mbt` and **11 × [0020]** in
this package's own `src/tesseract`. A clean clone of the `v0.1.17` tag, with
no build cache and no vendored snapshot, fails the same way — and a module
that depends on `riantr/tesseract@0.1.17` and imports the sqlite3-backed
packages **fails to build**, so this was a defect a consumer would hit.

**Three causes, three fixes.** The current core made `lexbuf.StringScanner`
read-only and sqlite3 0.2.4 constructs one → **sqlite3 0.2.5**. The current
core renamed `StringBuilder`'s `size_hint=` to `capacity=`, and this package
used the old name in **eleven** places → renamed. The current core stopped
promoting `Show::to_string`, and `tonyfettes/xlog@0.4.2` — which **proton
0.7.0** pulls — relies on it → **proton 0.10.1**, which pulls **xlog 0.5.1**.

**And the gate had said green.** The reason is worth stating plainly, because
it is the same shape as the two harness defects above:

- **`.mooncakes/` is a vendored snapshot, and it can disagree with the pins in
  `moon.mod`.** The nested modules' snapshot held sqlite3 **0.2.4** while their
  `moon.mod` pinned **0.2.3**, and `xlog` had been sitting there since
  **2026-10-07**. `moon add --upgrade` refreshes the direct dependency it was
  given; it does not re-resolve the whole closure.
- **A stale `_build/` makes a gate report green without rebuilding.** The
  nested modules' `moon test` re-ran an old binary and reported **9 of 9** and
  **6 of 6** against a dependency set that does not compile.

So the gate for this release was run again from a **deleted `_build/`**, and
the nested modules' pins were moved to the versions the published package
itself pins. The numbers in this file are that run's.

**What did not change:** the published surface. 531 symbols, the same
signatures, the same behaviour — the ceiling is still 9999 entries, the
checkpoint format is unchanged, and the analyser's own counters are identical
before and after the rename (**680 164** trace events, **103 040** steps,
**52** abstract findings), which is what a pure rename should look like.

**And the fuzz module had a defect of its own, hidden by the same stale
cache.** `qa/fuzz`'s hostile-input corpus held a **raw U+2028** (LINE
SEPARATOR) inside a string literal, alongside U+00A0 and U+FEFF. The current
lexer refuses it outright:

```
Error: [3001]  qa/fuzz/fuzz.mbt:97:64
  Lexing error: U+2028 LINE SEPARATOR is not allowed: a MoonBit line ends
  only with `\n` or `\r\n`. Inside a string literal, write it as an escape
  instead.
```

The three invisible characters are now written as `"\u{a0}"`, `"\u{2028}"` and
`"\u{feff}"`. **The characters the fuzzer feeds are unchanged** — only the way
the source spells them is — and `qa/fuzz` passes **6 of 6** against the
published 0.1.18 again. A corpus of hostile inputs is worth nothing if the
corpus itself does not compile; that is the fourth time in this record that a
check was reporting on something that was not the thing it claimed to check.

### 16. The CLI that had never been run, and the contract the prover could discharge

#### The analysers moved, and the record has to move with them

`@latest` is not a pin. The previous round measured `moonbit_static_analysis@0.6.0`
and `LunaFlow@0.1.40`; this round measured **0.6.1** and **0.1.41**, and **the same
tree gives a different set of numbers**:

| | 0.1.40 / 0.6.0 | 0.1.41 / 0.6.1 |
|---|---:|---:|
| LunaFlow findings | 138 | **86** |
| taint sinks | 60 | **8** |
| functions the analyser escalated for a contract | 60 | **44** |
| files · functions · statements | 75 · 1307 · 10 927 | 75 · 1307 · 10 927 |
| trace events · steps | 680 164 · 103 040 | 680 164 · 103 040 |

The trace is **byte-for-byte the same**, so the analyser's *model* of the code did
not change — its *rules* did: 0.1.41 dropped the `TAINT-INDEX-RANGE` family (32
findings) and halved `TAINT-INDEX` (37 → 17). **A peer analyser has to be recorded
by version, or the next round cannot compare with this one.**

The static analyser's interface index was rebuilt from the **current** pins this
time — the previous round's index was a stale snapshot holding proton 0.7.0 and
sqlite3 0.2.4 while `moon.mod` had moved on. On the fresh index the interface
count is **450 types** (64 without the dependency index) and the `MSA-002`
undefined-function finding is **still absent**, which re-checks the previous
round's conclusion on current ground rather than on a snapshot.

#### A contract, and the two obligations it discharged

`floor_div` in `src/tesseract/clock.mbt` now carries `//@ requires b != 0;`. The
L3 deductive layer went from **nothing** to:

| metric | before | now |
|---|---:|---:|
| functions with a contract | 0 | **1** |
| VCs proved | 0 | **2** |
| VCs failed | 0 | **0** |
| VCs unknown | 0 | **0** |

Both are `div-nonzero` verification conditions, at `clock.mbt:145` and `:146` —
the `/` and the `%`. The obligation was already true: the function is private
and its two callers pass the constants `86400000` and `146097`. The contract
states it where a reader can check it.

**The same two lines still carry `DIVISION-BY-ZERO` in the finding layer**, and
that is not a contradiction: the deductive layer reads `//@ requires`, the
abstract-interpretation layer does not. "The divisor may be zero" (without the
contract) and "b != 0 is proved" (with it) are two honest readings of the same
code, and the record says both.

**And the limit of that, which is why 31 index contracts were *not* written.** The
prover takes facts only from a function's own `requires`; its interval domain
absorbs a comparison only between a **name** and a **literal**; and
`arr.length()` is never a literal. So `i < arr.length()` can never be derived
from any contract, and every one of the 31 `INDEX-OOB` obligations stays
`unknown` whatever the contract says. A contract the prover cannot use would have
made the report look fuller without making the code any safer — and a false
contract is a silent lie, because the analyser does not check call sites and
nobody else would notice.

What a zero divisor actually does was measured rather than asserted: on **wasm**
it is `RuntimeError: divide by zero` and the process exits 1; on **native** the
process dies with `STATUS_INTEGER_DIVIDE_BY_ZERO` (`0xC0000094`) without
flushing its output. It is not a wrong answer a caller carries on from.

#### The CLI that had never been run

`cmd/sa` — the binary that puts a `moonbit_static_analysis` run into a SQLite
database — had unit tests over a **captured 0.4.0 scan** and had never been fed a
live one. The end-to-end map listed `cmd/sa unparsed` as exercised by the unit
suite only.

Feeding it this round's real 0.6.1 scan found a **real defect**. 0.6.x prints
`FOUND <kind> defects=<n> notices=<n> unchecked=<n> <path>`. The parser read
every field it did not recognise as a bare count — the 0.3.5 shape — and
`unchecked=59` is not a count: it starts with a letter, so the count came back as
zero and **overwrote the `defects=` read a field earlier**. A file with two
defects was stored as a file with none. The run-level counters were right — they
come from the analyser's own `SUMMARY` — but the per-file rows, the `files`
listing and the stored database carried the wrong number.

The fix is one line of intent: the bare-count fallback now only takes a field
that carries no `=` at all. The test was written **before** the fix and was red
against it — `0 != 2` — and is green after.

The cross-check is the point of running the thing at all: `cmd/sa`'s own numbers
now reproduce the analyser's `SUMMARY` line exactly — files 91, parsed 81
(89.0 %), partial 10, actionable 0, notices 651, unreliable 79, withheld 9,
total 730 — and its `unparsed` groups reproduce the analyser's `NOTPARSE`
groups: the same 2× "unexpected token `,`" and 8× "expected loop variable", with
the same example files.

#### The duplication that was a promise two copies had to keep

`qa/dup.mjs` reported **34 blocks / 240 lines**. Eight were in library code, and
four of them were one *fact* written out twice:

| the fact | the copies | where it lives now |
|---|---|---|
| the `INSERT` that writes one cell's closed-form digit | `cmd/main`'s `.solve` and the window's solve | `cell_insert_statement` |
| the occupancy and cursor readout | `cmd/main` and `cmd/persist` | `status_text` |
| how a refused cell is described | the same two solves | `refusal_text` |
| whether a memory session's options are usable | `cmd/memory` and `cmd/memory_db` | `options_are_usable` |

The window's own comment claimed that the two solves agree "cell for cell" — a
claim that two copies of one statement had to keep. It is now a fact about the
code. **34 → 26 blocks, 240 → 166 lines.**

**And the refactor found a latent panic.** The readout unwrapped
`coords_of(cursor)`. Moving it into the library put it under the SAST rule that
an unwrap needs a local check or a stated invariant, and the two waivers that had
covered the two copies named a reason about the *cursor* rather than about the
*readout*. The readout no longer unwraps: it prints the cursor's coordinates
when the position names a cell and leaves them off when it does not. The number
of established unwraps falls from **17 to 15** (8 guarded, 4 bounded, 3 waived,
**0 unproven**), and the two waivers are gone.

The **26** blocks that are left were reviewed and kept, each with a reason:
`Memory::put_with_ttl` and `Scope::put_with_ttl` are two types with the same
operation, which is deliberate API symmetry; the `ScanReport` field list cannot
drift silently because the compiler refuses a missing field; the optional-stamp
idiom is two lines; and the argv handling between `cmd/main` and `cmd/persist`
covers different commands, with no shared CLI package for the SQL binaries —
making one for a single helper would be a bigger change than the duplication it
removes.

#### The dependency set, and the three pins that cannot move here

Four direct pins moved: **proton 0.10.1 → 0.11.1**, **proton_contract 0.10.1 →
0.11.1**, **x 0.5.9 → 0.5.10**, **doubleML 0.164.70 → 0.164.71**. `proton_cli`
went with them (0.11.1), because the library and the CLI are version-keyed.

Three transitive pins are still behind — `lexer` 0.4.4 → 0.4.5, `uri` 0.1.2 →
0.1.3, `unicode` 0.6.0 → 0.8.1 — and **cannot be moved from here**: the pin
belongs to the package that depends on them, which is what `qa/deps.mjs` says in
its own words when it exits 1. The closure grew from 14 modules to 22, because
proton 0.11.1 pulls more of its own family than 0.10.1 did; every one of them is
current.

#### The published surface grows by four, and nothing else moves

**531 → 535** public symbols: 62 types, **175** fns (was 171), 291 methods, 7
consts. Four new functions — `cell_insert_statement`, `status_text`,
`refusal_text`, `options_are_usable` — and **no signature moved, no name
changed**. The four were added because a second copy of a fact is a promise two
copies have to keep, and the fix is one function rather than a convention.

---

## What the 0.1.13 sweep found, and what this round closed

Each of these was a defect, not a smell. Each was **shown to go red** before the
fix was accepted, because a green rule proves nothing until it has been made to
fail.

### 1. The checkpoint reader read files it did not understand — 4 HIGH

The format's own words: *"A checkpoint that carries a version this build does
not know is refused rather than half-read."* The code did not do that.

| the case | what the published 0.1.13 did |
|---|---|
| a header carrying an unknown format version | read it, on the caller's clock — so the minute-lived entry was **silently dropped** |
| a header cell whose key is not this format's | read it as a checkpoint (`open=ok entries=2`) |
| a checkpoint with no header cell at all | read it as a checkpoint |
| a `reload` of such a file | accepted it, and the store had already been emptied |

The fix: `decode_header` returns `Result[MemoryClock, String]` with a message
that names the reason; `read_header_cell` returns a `Result` that separates
"this is not a checkpoint" from "this is a checkpoint I cannot read"; `open`
refuses a file that holds cells but has no readable header (a file with zero
cells is still a new store); and `reload` checks the header **before** it
clears the store, so a refusal leaves the store holding what it held.

Four regression tests went into `src/tesseract_memory_db/store_test.mbt`.
**Against the old code all four fail; with the fix, 21/21 pass.** The four
cases are also measured from outside the package, by the probe in
`qa/contract_probe/`, which runs against the *published* package.

### 2. `Tesseract::write_cell` panicked on an out-of-range position — 1 HIGH

`write_cell` was public, returned `Unit`, and wrote whatever it was given:

```moonbit
let slot = slot_of(position)   // slot_of(0) == -1
db.cells[slot] = cell           // index out of bounds
```

Reproduced: with `write_cell` public, `write_cell(db, 0, cell)` raises
`PanicError`. A consumer of the published package could crash the process with
one call.

It is now **package-private**, along with `write_all`. Both are internal
machinery — `write_cell` is *"the single point every mutation goes through"*,
and the README already describes it that way — and every caller of both is
inside `src/tesseract`. While public they were also *unchecked*: `write_cell`
would store a cell whose own key, value and digit the library refuses
everywhere else, so a bad value was accepted at the write and failed later,
somewhere else, as a different kind of failure.

Closing this took the API audit's rule A3.1 from **17 findings to 6** — the
eleven that concerned these two functions are gone, because a function that is
not public cannot be an entry point. **This release closes the other six**, so the
rule is now at zero.

### 3. `.quit` had no regression test — 1

The "stop consuming arguments" behaviour was a previously-fixed bug with no
test in any layer. `cli-smoke.mjs` now carries **4** checks for it, asserting
on ASCII markers (`records :`, `INSERT`) rather than on the Chinese response
wording, so a translation does not break them.

### 4. Seven assertions read the message and never the code — 7

The code is what a caller branches on; the message is prose that may be
reworded. Four of the seven sat in `txn_test.mbt` and now assert the code as
well. The other three already did.

The **rule** that found them was also wrong, and that was the more interesting
half. It scoped "message-only" per *assertion*, so a test that pinned the code
on one line and read the wording on the next was reported as missing
something it had. It now scopes per **test**, and pairs by **value**: the
message of `r` is excused by the code of `r`, not by the code of some other
value in the same test. Re-scoped, the rule reports **0** findings — and it is
no longer vacuous: deleting one code assertion makes it fire, and that
mutation was run.

### 5. A stale dependency — 1

`riantr/moonbit_doubleML` 0.164.33 → **0.164.35**, moved by hand and
confirmed by the diff of `moon.mod`. The whole gate was then run *under the new
pins*, which is the part that matters: green under the old ones would have
been green about code that is no longer the code that ships. Every direct pin is
current at 0.1.15.

### 6. The line count had two spellings — 1

`cmd/main` named it (`sudoku_line_count`) and `cmd/persist` wrote the
arithmetic out inline. The values were identical, so the drift was in
encapsulation, not behaviour — but the agreement was a coincidence, because
nothing tied the two spellings together. The count now has one definition, in
`src/tesseract`, next to the `all_lines` whose count it is, and a regression
test asserts that the count is the number of lines.

The duplicate-code number went **234 → 240** as a result, and that is worth
saying plainly: the detector counts *textual* duplication, and the two files
now agree in two more places, so it sees one longer contiguous match. The
duplicated *logic* went down — the formula exists once now, in the package
that owns the thing being counted.

### 7. A false positive in the gate itself — 1

`typos` failed the build on `node.childs` in `qa/contract.mjs`. `childs` is
not a typo: it is the key the Mooncakes registry really uses in its published
`module_index.json`. The word is now declared in `_typos.toml`, with the
registry's URL in the comment, so the spelling check stays honest instead of
teaching the reader to ignore it.

### 8. A waiver in the audit tool that was not true — 1

The SAST tool waived five `unwrap`s, each on the strength of a stated
invariant. One of them said *"Lattice's fields are private, so a caller cannot
build a lattice that disagrees with its cells."* **They are not private** —
MoonBit's `pub struct` exposes its fields, they are in the published
`pkg.generated.mbti`, and five packages read them. A waiver is a claim, and a
false claim is worse than no waiver at all. The claim is now the true one (the
only writer of a cell is package-private, so a stored cell's position always
agrees with its slot), and every waiver names the precondition it rests on.

**The claim is now true in a second sense as well: `Lattice`'s fields *are*
private**, and the waiver says so.

### 9. The contract audit was measuring the wrong thing in two places — 2

Both were found by mutation, and both are the kind of defect that makes a QA
number a lie:

- The published-artifact findings and the working tree's findings were one
  list. The four checkpoint defects above are real **in the published
  0.1.13** and fixed **in the tree**; a single list said the tree was broken
  and said the tree was fine, in the same breath. They are now three scopes —
  the tree, the published artifact, and the drift between them — and the exit
  code means *the tree has a defect*, nothing else.
- The tree's own refusals were not measured at all. A nested module cannot
  reach the tree by path (`moon.mod` accepts only versioned registry
  dependencies), and a probe inside the tree would be a package of the tree,
  and a package of the tree is part of the published surface — which a round
  that is not a release does not change. So the tree's refusals are measured by
  the tree's own tests, with the four test names pinned in the audit: a test
  that is renamed or deleted is reported as a **missing refusal**, not as a
  silent pass. Both mutations were run.

---

## What was found and deliberately not fixed

These are findings, and they are real. They are not fixed here, and this
section says why.

### The error vocabulary is not unified — A2.1 (8) and A2.2 (2)

Answered and recorded rather than churned into the surface: see
"What this round changed → 4". The unification is planned as its own release,
because it changes eight published signatures, ~86 call sites and the README's
error table, and a release that breaks the surface in two unrelated ways is a
release nobody can read.

### 31 public symbols the library does not call itself

`all_slabs`, `coord_filter`, `fixed_clock`, `line_key`, `neighbours`,
`pad_left`, `parse_error_message`, `peer_count`, `plane_through`,
`solve_lattice` and 21 more. Each is a caller's tool that the library has no
use for, and each is recorded in the audit's per-item waiver list with the
reason it exists. A waiver that stops matching is reported as A5.1, so the
list cannot rot silently.

### 11 package edges crossed only from outside the package

The 11 `cmd/*` edges are crossed by the command-line smoke suite and the
Gherkin features, which drive the binaries as real processes — a stronger
crossing than a test in the same package. **Every library-to-library edge is
crossed by an in-tree test**; that was the half this round closed.

### The registry's index names the executables' types — 3 LOW findings

The published index lists 22 types in the `cmd/*` packages — `Cli`, `StateReq`,
`CellView` and their kin — that no consumer can reach, because an executable
package cannot be imported at all. The registry builds that index from the
packages' own interface files, so every re-publish reproduces it, and it is not
this repo's to fix. The three findings are `LOW`, they are about the registry's
index rather than about the module's code, and they do not make the exit code
non-zero: the exit code means *the working tree has a defect*.

### The four checkpoint defects are closed in the artifact, not only in the tree

They were fixed in the tree in the previous round and were closed in the
published package by this one. The probe of the published 0.1.18 passes 9 of 9:
the unknown version, the wrong header key, the missing header and the reload are
all refused, the store keeps what it held when the reload is refused, and every
accessor of the two opaque value types returns the number the contract names.

---

## What is not claimed

- **The performance and load rows were not re-measured this round.** The
  machine ran at **57–88 %** load, so an exponent fitted here would describe
  the machine rather than the program; rows **13** and **14** keep the
  **0.1.21 record** and say so. What *was* measured is the branch model's own
  cost on the write path — **3 ns** per file write — and two **negative**
  results: the write path and the memory's construction are **not resolved**
  against the pre-Loop-3 tree, because the run-to-run spread inside one side
  is wider than the distance between the two sides. A measurement that cannot
  separate what it was asked to separate is a measurement of neither, and the
  branch model is therefore **not claimed** to be free — only to be small
  where it could be measured.
- **The LunaShield sweep's 0 findings is a statement about 96 files under 86
  rules, not a verdict that the tree has no defect.** `riantr/LunaShield@0.4.15`
  scanned **96** files / **1 436 774** bytes under the **31** rules that apply to
  the languages present (11 MoonBit, 10 JavaScript, 10 JSON); **9** of the 11
  MoonBit rules were shown to fire on planted probes and the other two were not
  exercised. **72** files were skipped as unregistered language (`.md`, `.pkg`,
  `.mbti`, `.feature`, `.ps1`, `.html`, `.png`, …), the `.repos` dependency
  snapshot and `dist/` were ignored; `README.mbt.md` traps the tool's literate
  reader on its one non-BMP character and was scanned only as a copy with that
  character substituted, and all **17** of its MoonBit fences are display-only
  (`moonbit nocheck`) — so not a line of its code is analysed either way. The
  run says: no rule in that pack matched on those 96 files (`raw_hits = 0`). It
  does not cover the 72 skipped files, and it is not a vulnerability assessment.
- **The published 0.1.22 was verified from the outside, and that is not the
  same as audited.** Verified: the registry reports `latest = 0.1.22`,
  `build = success`, `license = MIT`, `yanked = False`; the publish workflow
  ran green and the GitHub release `v0.1.22` is marked Latest; the checkpoint
  probe passes **9 of 9** against the published package; `qa/fuzz` passes
  **6 of 6** against it; `qa/contract.mjs` reports **0 drift** (the tree and
  the published index name the same **566** symbols, and all **15** interface
  files are byte-identical); and a scratch consumer that pins only **0.1.22**
  forks a branch, switches into it, reads the parent's value back after
  switching to `main`, gets the ancestor chain `[main][feature]`, sees a
  durable store **refuse** a write while it is in a branch, and reads back a
  markdown document written on a manual clock at zero. Not audited: the probe
  covers the checkpoint contract's refusals, the round trip and the accessors
  of the two opaque value types — not the 566 symbols.
- **The published 0.1.21 was verified from the outside, and that is not the
  same as audited.** Verified: the registry reports `latest = 0.1.21`,
  `build = success`, `license = MIT`, `yanked = False`; the checkpoint probe
  passes **9 of 9** against the published package; `qa/fuzz` passes **6 of 6**
  against it; `qa/contract.mjs` reports **0 drift** (the tree and the published
  index name the same 555 symbols, and the 15 interface files are
  byte-identical); and a scratch consumer that pins only **0.1.21** opens a
  durable memory as a markdown document, rewrites a note, reopens the file by
  its name alone and reads the **old value** back out of it — the version ring
  travelling through the document — while the checkpoint on a `.db` path still
  opens and still carries no versions. That last check is the one that caught
  0.1.17, and it is run after every publish for that reason. Not audited: the
  probe covers the checkpoint contract's refusals, the round trip and the
  accessors of the two opaque value types — not the 555 symbols.
- **0.1.15 and 0.1.17 are still published, and that is a decision rather than an
  oversight.** Both were measured on a toolchain the core has since moved under
  — 0.1.16 and 0.1.18 are the releases that made that same code buildable again
  — so a consumer on the current toolchain cannot build against either of them.
  The registry reports **0.1.15 and 0.1.17 as published and not yanked**, and
  they are left that way: `moon deprecate` applies to **every** version of a
  module at once, so there is no way to mark two versions without marking all
  of them, and deprecation does not affect version selection — it only warns.
  Marking the working releases deprecated to warn about two broken ones would be
  a worse lie than leaving the list alone. The README says so where a reader
  will meet it.
- **The 3 `LOW` findings against the published artifact are about the
  registry's index, not about the module's code.** They name `cmd/*` types that
  no consumer can reach, because an executable package cannot be imported at
  all. The registry builds that index from the packages' own interface files, so
  every re-publish reproduces them, and they do not make the exit code non-zero:
  the exit code means *the working tree has a defect*.
- **The two analysers' verdicts are about the code, not about the release.**
  `moonbit_static_analysis` reports `actionable = 0`, and LunaFlow's **126**
  findings on this tree are may-claims, coverage gaps and provenance notes —
  **no row is a dynamically witnessed counterexample** (`witnessed` is
  `static` or `no` on all of them). The 51 `certain` rows were each checked
  against their guard: every one is discharged by a guard shape the interval
  domain does not carry — an Option tested with `!= None` and then unwrapped,
  a length excluded by `== 1`, two lengths compared to each other or to a
  computed value, a length built by a counted loop, a value bounded by the
  panic of `String::at` or by its only caller — and *The LunaFlow sweep*
  measures each shape carried or lost in a 13-function probe. Neither tool
  compiles a package, checks a dependency set, or opens a consumer's build. The
  defect that made 0.1.17 unusable was found by *running* them, and it would
  have been found by any build: a tool that reports on the code is not a tool
  that reports on what will ship.
- **A contract does not make the analyser's finding go away, and both readings
  are recorded.** `floor_div` now has a `//@ requires b != 0;` the deductive
  layer discharges, and the abstract-interpretation layer still reports
  `DIVISION-BY-ZERO` on the same two lines because it does not read contracts.
  Saying only "2 VCs proved" would overstate what changed.
- **31 index obligations are still `unknown`, and no contract can change that.**
  The prover's facts come only from a function's own `requires`, and its
  interval domain absorbs only a comparison between a **name** and a
  **literal** — `arr.length()` is neither, so `i < arr.length()` is not
  derivable from any contract. This is a limit of the tool, recorded as one, and
  the guards in the code were not rewritten to please it.
- **`cmd/sa`'s fix was measured against one real scan and one synthetic one.**
  It reproduces the analyser's `SUMMARY` line and its `NOTPARSE` groups exactly;
  it has not been run against a 0.3.5 or 0.4.0 scan since the fix, though the
  unit suite still covers both grammars and stayed red-when-red / green-when-green.
- **Coverage of `cmd/` is 0 %.** The binaries have no in-process tests; they
  are driven as processes by `cli-smoke.mjs` (**119** checks) and `gui-smoke.mjs`
  (**45** checks), and the line-coverage tool cannot see that.
  `src/tesseract_memory_cli` was the same — 0 %, covered only from outside the
  package — and is now at **23.1 %** because it has a test file of its own.
  23.1 % is not good coverage; it is the difference between none and some. This
  round moved one `options_are_usable` there and added no tests to it, which is
  the one place this round's refactor made coverage thinner rather than
  thicker: three branches of `problem()` moved out of two `cmd/*` binaries and
  into a package at 23.1 %.
- **Two measurements sit at the floor of what this machine can resolve**, and
  are printed as floors rather than as laws: the checkpoint's reload time
  (**4.0 … 11.0 ms** against a ~45 ms process launch, so no exponent is fitted
  over it) and the SQL store's drift over a run (the log clock is 1 ms and the
  whole run spans 9 ms — the **1.00×** ratio is **not resolved**). The durable
  store carries the drift answer instead: 1.71× over 50 → 400 puts, exponent
  **1.08**.
- **The durable store's per-block figures are single samples of a cost the
  disk decides.** The exponent over the whole run (**1.20–1.22** over two clean
  runs) is the one that holds; the **4.78–5.16 → 8.25–10.70 ms** figures move
  about between runs, and the record quotes both runs rather than the one that
  looked better.
- **The full side-5 lattice cannot be loaded in one process** here: the
  command line exceeds what the platform carries, so the executor's largest
  measured load is 384 rows, not 625.
- **Peak memory of a large lattice was not measured.** The cell count and the
  open time are reported instead.
- **The audit tools are not a substitute for a human reading the diff.** They
  read the tree; they do not read the intent.
- **A rule that reports zero findings is not the same as a defect that does
  not exist.** Every rule that moved here was made to fail on purpose, and the
  mutation is named above. The one added this round was proven the same way: it
  went red against the unfixed parser and green after.

---

## Reproducing this

Every number above comes from a tool in `qa/`, run from the repository root:

```sh
node qa/sast.mjs          # static audit
node qa/dast.mjs          # hostile argv
node qa/deps.mjs          # dependency closure, SQLite, NVD
node qa/integration.mjs   # the module's own dependency graph
node qa/api.mjs           # public-surface audit
node qa/contract.mjs      # published surface, checkpoint contract, error codes
node qa/e2e.mjs           # command surface across four layers
node qa/gherkin.mjs       # the feature files
node qa/dup.mjs           # duplicate code
moonx riantr/LunaShield@latest . --ignore README.mbt.md --format console,json --out <dir>
                          # peer SAST; without --ignore it traps on README.mbt.md's one non-BMP character
moonx riantr/LunaFlow@latest . --funnel --metrics --out <dir>
                          # peer trace analysis; resolves to 0.1.50, nine releases after §14's 0.1.41
node qa/coverage.mjs      # coverage (after `moon coverage analyze -- -f cobertura`)
node qa/perf.mjs          # performance and load (about four minutes)
cd qa/fuzz && moon test --target native   # fuzz, against the published package
```

`qa/fuzz` and `qa/contract_probe` are **nested modules**: they have their own
`moon.mod`, so the parent module's build never sees them, they carry their own
gate, and they can never be published. `qa/fuzz` and `qa/contract_probe` both
depend on the **published** `riantr/tesseract@0.1.22`, so they measure what a
consumer gets rather than what is sitting in the working tree — which is why the
checkpoint contract reports its findings against the published artifact and none
against the tree. The version is pinned in `qa/contract_probe/moon.mod` and
`qa/fuzz/moon.mod`, and the contract audit reads it from the first of those:
**two** places to bump when the next release lands, and the audit's own
`[C1.7]` check is what tells you the second one was missed. Both modules pinned
0.1.21 until 0.1.22 existed, because a probe of a published artifact cannot pass
before the artifact does — so the pin moves **after** the tag, not before it.

The house gate, unchanged and green at the end of this round — **run from a
deleted `_build/`, which is the rule 0.1.18 added to `LOOP9.md`**:

```sh
moon fmt --check
moon check --target wasm --deny-warn
moon check --target js --deny-warn
moon check --target native --deny-warn
moon check --target wasm-gc --deny-warn
moon test --target wasm --deny-warn     # 469 passed, 0 failed
moon build --target wasm
typos
node cli-smoke.mjs                      # 112 checks
node gui-smoke.mjs                      # 45 checks
cd qa/contract_probe && moon fmt --check && moon check --target native --deny-warn && moon test --target native   # 9 passed
cd qa/fuzz          && moon fmt --check && moon check --target native --deny-warn && moon test --target native   # 6 passed
```

And the two nested modules, which the gate above does not see:

```sh
cd qa/contract_probe && moon fmt --check && moon check --target native --deny-warn && moon test --target native   # 9 passed
cd qa/fuzz && moon fmt --check && moon check --target native --deny-warn && moon test --target native               # 6 passed
```
