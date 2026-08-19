# Sources and provenance

MoonIcal is an original MoonBit implementation written from specifications. It
is not a source-code port of another calendar library.

Normative references:

- RFC 5545, *Internet Calendaring and Scheduling Core Object Specification
  (iCalendar)*, <https://www.rfc-editor.org/rfc/rfc5545.html>.
- RFC 7986, *New Properties for iCalendar*, consulted for extension-preserving
  behavior, <https://www.rfc-editor.org/rfc/rfc7986.html>.
- RFC 6868, *Parameter Value Encoding in iCalendar and vCard*,
  <https://www.rfc-editor.org/rfc/rfc6868.html>.
- ISO 8601 concepts are used for user-facing CLI date input; the serialized
  calendar format remains RFC 5545 basic DATE/DATE-TIME.

The civil-date conversion in `datetime.mbt` is based on Howard Hinnant's
public-domain `days_from_civil`/`civil_from_days` algorithm, with attribution in
the source. All test calendars in this repository were created for MoonIcal.

The repository contains no third-party images, generated media, copied source
trees, or bundled timezone database.

## Ecosystem awareness

The public descriptions of `ciqingweiyang/mooncal`, `cjkzD/rrule_lab`,
`lxz123411/moonrrule`, and `100kkk/moon-schedule` were reviewed to identify
feature overlap and document MoonIcal's distinct scope. No code, tests, fixtures
or documentation were copied from those projects. See
[`docs/ecosystem-comparison.md`](docs/ecosystem-comparison.md).
