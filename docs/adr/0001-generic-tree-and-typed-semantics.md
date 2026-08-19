# ADR 0001: Generic tree with typed semantic operations

Status: accepted, 2026-08-19.

RFC 5545 is extensible and deployed calendars frequently contain vendor
properties. Modeling only known fields would discard data; treating everything
as strings would make recurrence and validation unsafe.

MoonIcal therefore stores a generic `Component`/`Property` tree and layers typed
date, recurrence, occurrence, validation, and free/busy operations on top. This
keeps parse/write forward-compatible while preserving a strongly typed API for
the behavior the project claims to implement.
