# Limits and non-goals

MoonIcal 0.1 is a calendar data library, not a CalDAV server or graphical
calendar application.

- Named TZID values are retained. The library does not bundle the IANA timezone
  database; callers that need globally correct instant conversion must resolve
  TZIDs in their application layer.
- Floating and unresolved named times compare by their civil fields. Do not mix
  them with UTC values when an exact cross-zone ordering is required.
- VTIMEZONE, VTODO, VJOURNAL, VALARM, and VFREEBUSY are available through the
  generic component API but only VEVENT has high-level expansion helpers.
- Detached RECURRENCE-ID overrides and RANGE=THISANDFUTURE are not merged.
- Leap-second values parse but recurrence expansion rejects them.
- Folding counts UTF-8 octets and never splits a Unicode scalar. A single scalar
  wider than a caller-supplied nonstandard fold width is emitted intact.
- The parser accepts CRLF, LF, and CR line endings; the writer always emits
  canonical CRLF.
