///|
/// How many previous values a **write** keeps.
///
/// The ring is a ring and not a history: a memory that remembered everything a
/// key had ever said would grow without bound, and the question a caller
/// actually asks is "what did this say before?" — which four answers.
///
/// Four is enough for an agent that rewrites a note once a cycle and wants to
/// see the last few cycles, and it bounds what one write can cost at five
/// values rather than one.
///
/// A **document** may carry more than this: the reader keeps what the
/// document says, so a hand-written document comes back the way it went in.
/// The depth is a bound on what a write makes, not on what a document holds.
pub const VERSION_RING_DEPTH : Int32 = 4

///|
/// One thing the memory remembers.
///
/// The fields are **private**, and the accessors below are how a caller reads
/// them. The entry is a value the memory owns: it is written, touched, and
/// eventually removed, and nothing outside this package writes one. An entry
/// that could be assembled from outside would be one the memory had never
/// agreed to — an entry whose deadline and window disagreed, say, which is
/// exactly the kind of thing `Entry::make` and `Memory::restore_entry` exist
/// to prevent.
///
/// The entry says which **scope** it is in, because a key is unique only
/// within a scope: the key `todo` in `default` and the key `todo` in `notes`
/// are two entries, and an entry that did not say where it lived could not be
/// told from the other.
///
/// The entry carries the **metadata** it was written with. The metadata is a
/// value, and a copy of the entry copies it with it: an entry that has been
/// touched is the same entry, with a new deadline and a new hit count, and not
/// a different entry that happens to have the same key.
///
/// The entry carries whether it is **pinned**. A pinned entry is never thrown
/// away to make room for another one — it is not a candidate for eviction at
/// all. The pin says nothing about expiry: a pinned entry with a lifetime
/// still dies when its time is up, because "do not evict me" and "never die"
/// are two different promises.
///
/// The entry carries the **versions** it has had: the values it held before
/// the one it holds now, newest first. A version is history, not content — it
/// is not live, it is not counted against the byte budget, and it cannot
/// throw a live entry out to make room for itself.
pub struct Entry {
  priv scope : String
  priv key : String
  priv value : String
  priv added_at : Int64
  priv deadline : Int64
  priv window_ms : Int64
  priv sliding : Bool
  priv last_seen : Int64
  priv hits : Int64
  priv importance : Double
  priv metadata : Metadata
  priv pinned : Bool
  priv versions : Array[String]
}

///|
/// The scope the entry is in.
///
/// The key is unique **within** a scope, so an entry that did not say where it
/// lived could not be told from the same key in another scope.
pub fn Entry::scope(self : Entry) -> String {
  self.scope
}

///|
/// The key of the entry.
pub fn Entry::key(self : Entry) -> String {
  self.key
}

///|
/// The value of the entry.
pub fn Entry::value(self : Entry) -> String {
  self.value
}

///|
/// When the entry was written, in milliseconds since the Unix epoch.
pub fn Entry::added_at(self : Entry) -> Int64 {
  self.added_at
}

///|
/// When the entry dies, in milliseconds since the Unix epoch.
///
/// A zero deadline is an ordinary deadline for an entry **with** a window, and
/// the deadline an entry that never expires carries. `Entry::expired` decides
/// by the window, so the two cannot be confused.
pub fn Entry::deadline(self : Entry) -> Int64 {
  self.deadline
}

///|
/// How long the entry lives, in milliseconds. Zero for an entry that never
/// expires.
pub fn Entry::window_ms(self : Entry) -> Int64 {
  self.window_ms
}

///|
/// Whether a read pushes the entry's deadline forward.
pub fn Entry::sliding(self : Entry) -> Bool {
  self.sliding
}

///|
/// When the entry was last read, in milliseconds since the Unix epoch.
pub fn Entry::last_seen(self : Entry) -> Int64 {
  self.last_seen
}

///|
/// How many times the entry has been read.
pub fn Entry::hits(self : Entry) -> Int64 {
  self.hits
}

///|
/// An entry, built from its parts.
///
/// The fields of an entry are private, so this is the only way to build one.
/// It exists for the store that has to put an entry back exactly as it was —
/// a checkpoint that was read from a file, where the entry's deadline, its age
/// and its hit count are facts that a write would change rather than
/// restore. A caller that builds an entry this way still cannot put it in a
/// store: `Memory::restore_entry` is what does that, and it is what checks
/// that the entry is one the store can honour.
///
/// The arguments are the entry's fields in the order they are declared.
pub fn Entry::make(
  scope : String,
  key : String,
  value : String,
  added_at : Int64,
  deadline : Int64,
  window_ms : Int64,
  sliding : Bool,
  last_seen : Int64,
  hits : Int64,
  importance : Double,
  metadata : Metadata,
  pinned : Bool,
) -> Entry {
  {
    scope,
    key,
    value,
    added_at,
    deadline,
    window_ms,
    sliding,
    last_seen,
    hits,
    importance,
    metadata,
    pinned,
    versions: [],
  }
}

///|
/// The values this entry held before, newest first.
///
/// These are **not** entries: they are not live, they are not counted against
/// the budget, a search does not find them, and they cannot be evicted — there
/// is one entry per key, and this is what that entry said before.
///
/// The ring is empty for an entry that has never been written twice.
pub fn Entry::versions(self : Entry) -> Array[String] {
  let out : Array[String] = []
  for version in self.versions {
    out.push(version)
  }
  out
}

///|
/// The entry with a ring of previous values.
///
/// This is how a store that keeps a history puts one back: the entry is built
/// the ordinary way and the ring is attached to it, so the entry that goes
/// into the store is the entry that was read.
///
/// The ring is bounded — see `VERSION_RING_DEPTH` — and it is history rather
/// than content: the bytes it takes are not counted against the memory's
/// budget, so a superseded value can never cost a live entry its room.
pub fn Entry::with_versions(self : Entry, versions : Array[String]) -> Entry {
  let ring : Array[String] = []
  for version in versions {
    ring.push(version)
  }
  {
    scope: self.scope,
    key: self.key,
    value: self.value,
    added_at: self.added_at,
    deadline: self.deadline,
    window_ms: self.window_ms,
    sliding: self.sliding,
    last_seen: self.last_seen,
    hits: self.hits,
    importance: self.importance,
    metadata: self.metadata,
    pinned: self.pinned,
    versions: ring,
  }
}

///|
/// True when the entry is past its deadline.
///
/// The boundary is *exclusive at the live end*: an entry with deadline `D` is
/// live while `now < D` and expired at `now == D`. A TTL of 1000ms therefore
/// gives exactly 1000 milliseconds of life, and the entry written at t=0 is
/// gone at t=1000 — not a millisecond later, and not a millisecond earlier.
///
/// Whether an entry has a deadline at all is decided by its **window**, not
/// by its deadline. An entry with no deadline has a window of zero, and a
/// deadline of zero is an ordinary deadline — the one an entry written at
/// t=0 with the shortest lifetime there is would have. Deciding it by the
/// deadline instead would make that entry live forever.
pub fn Entry::expired(self : Entry, now_ms : Int64) -> Bool {
  if self.window_ms == 0L {
    false
  } else {
    now_ms >= self.deadline
  }
}

///|
/// How long the entry has been in the memory, in milliseconds.
pub fn Entry::age_ms(self : Entry, now_ms : Int64) -> Int64 {
  now_ms - self.added_at
}

///|
/// How long the entry has been untouched, in milliseconds.
pub fn Entry::idle_ms(self : Entry, now_ms : Int64) -> Int64 {
  now_ms - self.last_seen
}

///|
/// The entry as it is after being read at `now_ms`.
///
/// A read counts as a use — the hit count goes up and the idle clock restarts.
/// A sliding entry also gets its deadline pushed forward by a whole window,
/// which is the whole difference between it and an absolute one.
pub fn Entry::touched(self : Entry, now_ms : Int64) -> Entry {
  {
    scope: self.scope,
    key: self.key,
    value: self.value,
    added_at: self.added_at,
    deadline: if self.sliding && self.window_ms > 0L {
      instant_after(now_ms, self.window_ms)
    } else {
      self.deadline
    },
    window_ms: self.window_ms,
    sliding: self.sliding,
    last_seen: now_ms,
    hits: self.hits + 1L,
    importance: self.importance,
    metadata: self.metadata,
    pinned: self.pinned,
    versions: self.versions,
  }
}

///|
/// How much this entry counts, in `0.0..1.0`.
///
/// The importance is the weight the search score is built from, so an entry at
/// 0.2 is found a fifth as strongly as the same entry at 1.0.
pub fn Entry::importance(self : Entry) -> Double {
  self.importance
}

///|
/// The labels this entry carries.
///
/// The metadata is a **value**: a copy of the entry copies it, and the pairs
/// behind it cannot be reached and changed by a caller.
pub fn Entry::metadata(self : Entry) -> Metadata {
  self.metadata
}

///|
/// Whether the entry is pinned.
///
/// A pinned entry is never evicted to make room for another one. It still
/// takes up room — it is still counted against the capacity and the byte
/// budget — and it still expires when its lifetime is up.
pub fn Entry::pinned(self : Entry) -> Bool {
  self.pinned
}

///|
/// What kind of thing this entry is, or `None` when it says nothing.
///
/// The kind is the value of the `kind` label, so an entry that was written
/// without one has no kind — and so does an entry whose kind was set to
/// nothing.
///
/// A label may carry several values, and the kind is the first of them: the
/// labels are kept in order, so that is the same value on every run.
pub fn Entry::kind(self : Entry) -> String? {
  let values = self.metadata.values(KIND_LABEL)
  if values.length() == 0 {
    None
  } else {
    Some(values[0])
  }
}

///|
/// A one-line description of the entry, for a report.
///
/// The labels are in the line when the entry has any, and are left out when it
/// has none: a line that says "meta " and nothing after it is noise.
pub fn Entry::describe(self : Entry, now_ms : Int64) -> String {
  self.key +
  " (age " +
  self.age_ms(now_ms).to_string() +
  "ms, hits " +
  self.hits.to_string() +
  ", importance " +
  self.importance.to_string() +
  (if self.metadata.is_empty() {
    ""
  } else {
    ", meta " + self.metadata.describe()
  }) +
  (if self.pinned { ", pinned" } else { "" }) +
  ", " +
  (if self.window_ms == 0L {
    "no deadline"
  } else {
    "expires in " + (self.deadline - now_ms).to_string() + "ms"
  }) +
  ")"
}
