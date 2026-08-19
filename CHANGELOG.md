# Changelog

All notable changes follow [Keep a Changelog](https://keepachangelog.com/) and
the project uses Semantic Versioning.

## [0.1.0] - 2026-08-19

### Added

- Loss-preserving RFC 5545 content-line and component parser.
- Deterministic serializer with content-line folding.
- Gregorian date/time arithmetic across 1..9999.
- RRULE parsing and bounded expansion for all seven frequencies and the
  standard BYSECOND, BYMINUTE, BYHOUR, BYDAY, BYMONTHDAY, BYYEARDAY,
  BYWEEKNO, BYMONTH, and BYSETPOS selectors.
- RDATE and EXDATE event-set evaluation.
- Event validation and merged free/busy periods.
- Native `moonical` CLI and runnable examples.
- Loss-preserving structured JSON import and export.
