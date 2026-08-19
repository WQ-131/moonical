# Changelog

All notable changes follow [Keep a Changelog](https://keepachangelog.com/) and
the project uses Semantic Versioning.

## [Unreleased]

### Added

- RFC 6868 caret encoding for parameter values.
- Typed parsing and formatting for RFC 5545 UTC-OFFSET values.
- JSON validation reports and strict warning handling in the CLI.
- Ecosystem comparison and OSC2026 acceptance self-check documentation.
- Four-target CI build verification and generated-interface consistency checks.
- Regression tests for parser and recurrence resource limits and generic
  unsupported-component roundtrips.

### Fixed

- Cancelled events are excluded from occurrence expansion, while transparent
  events no longer block free/busy time.
- Occurrence queries now use consistent closed-open interval boundaries.
- VEVENT validation now checks DATE/DATE-TIME consistency, timezone parameter
  use, status tokens, positive ranges, and malformed RDATE/EXDATE values.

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
