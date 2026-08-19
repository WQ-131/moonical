# Architecture

MoonIcal separates syntax, generic representation, and calendar semantics:

1. `contentline.mbt` unfolds physical lines and parses names, parameters, and
   raw values.
2. `parser.mbt` constructs a generic component tree. Unknown `X-*` properties
   and components survive a parse/write roundtrip.
3. `datetime.mbt` implements deterministic civil-time arithmetic without host
   timezone state.
4. `rrule.mbt` parses recurrence rules and expands one frequency period at a
   time. BYSETPOS is applied after the candidates for that period are sorted.
5. `calendar.mbt` evaluates VEVENT recurrence sets and merges free/busy ranges.
6. `validate.mbt` adds policy without preventing loss-preserving parsing.

Parsing and writing are intentionally generic. Typed semantic operations are
opt-in, so a newer property does not become unreadable merely because MoonIcal
does not understand its meaning yet.

All potentially unbounded operations require explicit limits. This is part of
the public design, not only an implementation safeguard.
