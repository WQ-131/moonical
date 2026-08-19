# RFC 5545 compatibility

| Area | v0.1 status |
|---|---|
| Content-line unfolding and parameters | Supported, including RFC 6868 caret escapes |
| TEXT escaping | Supported |
| DATE and DATE-TIME | Supported |
| UTC-OFFSET | Supported, including optional seconds |
| DURATION | Supported |
| Generic components and X-properties | Supported, loss-preserving |
| VEVENT typed operations | Supported with DATE/DATE-TIME consistency checks |
| STATUS:CANCELLED / TRANSP:TRANSPARENT | Applied to occurrences and free/busy |
| RRULE frequencies | SECONDLY through YEARLY |
| RRULE BY-parts | All standard BY-parts parsed and expanded |
| RDATE / EXDATE | Supported for DATE and DATE-TIME lists |
| VTODO / VJOURNAL / VALARM / VTIMEZONE | Parsed and serialized generically |
| Free/busy calculation | Derived from expanded VEVENT intervals |
| Structured JSON model roundtrip | Supported; not JSCalendar |
| Detached RECURRENCE-ID overrides | Preserved, not merged |
| PERIOD-valued RDATE | Preserved, not semantically expanded |

Unknown extension data is kept in the model and emitted again. Canonicalization
may reorder properties and child components but never intentionally discards
them.
