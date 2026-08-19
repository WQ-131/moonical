# Contributing

Issues and pull requests are welcome. Please keep changes focused and add tests
for observable behavior.

```bash
moon install
moon info
moon fmt --check
moon check --target all --deny-warn
moon build --target all
moon test --target all --deny-warn
moon run examples/meeting
moon run cmd/main -- validate examples/fixtures/team-calendar.ics --strict
moon package --list
```

Run `moon fmt` before committing if `moon fmt --check` reports a difference.
Generated `.mbti` interface changes must be reviewed and committed when a
public API changes.

Use one issue per feature or defect. Public API changes require an entry in
`CHANGELOG.md` and, when the trade-off is non-obvious, a short ADR under
`docs/adr/`.

Do not copy test suites or implementation code from another calendar library
without first documenting its origin and license in `SOURCES.md`.
