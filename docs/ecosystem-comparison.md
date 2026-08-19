# Ecosystem comparison and project positioning

MoonIcal is a strict, bounded RFC 5545 infrastructure library for MoonBit. It
is not intended to claim that MoonBit previously had no calendar packages.
This document records the closest known packages as of 2026-08-19 and explains
where MoonIcal deliberately differs.

## Closest MoonBit packages

| Package | Publicly documented focus | Relationship to MoonIcal |
| --- | --- | --- |
| `ciqingweiyang/mooncal` | ICS parsing, common RRULE expansion, VTODO queries, VFREEBUSY queries, summaries and basic export | Broad feature overlap. MoonIcal focuses on stricter RFC primitives, deterministic loss-preserving roundtrips, explicit resource bounds and four-target portability; it does not provide high-level VTODO queries. |
| `cjkzD/rrule_lab` | Explainable RFC 5545 recurrence-rule experiments | RRULE overlap. MoonIcal integrates recurrence into a complete component/property model, validator, writer and CLI. |
| `lxz123411/moonrrule` | Timezone-safe recurrence and scheduling | RRULE overlap. MoonIcal retains named TZID values but intentionally does not resolve them without an application-provided timezone database. |
| `100kkk/moon-schedule` | Cron and RFC 5545 scheduling rules | Scheduling overlap. MoonIcal handles complete `.ics` documents and does not implement Cron. |

The table compares public project descriptions and APIs, not implementation
internals. MoonIcal does not copy source or tests from these projects.

## Distinct scope

MoonIcal's reusable value is the combination of the following guarantees:

- a generic component/property tree that preserves unknown components,
  properties, parameters and `X-*` extensions;
- RFC 6868 parameter caret escaping and UTF-8-octet-aware content-line folding;
- deterministic canonical CRLF output and parse/write/parse roundtrips;
- all seven RFC 5545 recurrence frequencies and all standard `BY*` selectors;
- explicit parser limits for physical lines, unfolded line length, component
  depth and property count;
- explicit recurrence bounds for query window, emitted occurrences and scanned
  periods;
- stable semantic diagnostics and JSON reports suitable for CI;
- the same library API checked and tested on native, JavaScript, Wasm and
  Wasm-GC;
- a native file-oriented CLI for validation, canonical formatting, listing,
  JSON conversion, recurrence expansion and free/busy calculation.

These properties make MoonIcal suitable as a defensive interchange layer for
services, developer tools and Wasm applications that process untrusted `.ics`
input.

## Intentional non-goals

MoonIcal 0.1 does not compete on breadth of calendar application features. It
does not provide high-level VTODO queries, CalDAV synchronization, iTIP/iMIP
invitation workflows, a bundled IANA timezone database, a GUI, or automatic
merging of detached recurrence overrides. Generic syntax preservation is not a
promise of high-level semantics for every component.

## Originality

MoonIcal was implemented from the RFCs listed in
[`SOURCES.md`](../SOURCES.md). Existing packages are used only for ecosystem
positioning. Any future reuse of third-party code or fixtures must first record
the exact source, version and license in `SOURCES.md`.
