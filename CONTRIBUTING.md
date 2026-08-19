# Contributing

Issues and pull requests are welcome. Please keep changes focused and add tests
for observable behavior.

```bash
moon install
moon fmt
moon check --deny-warn
moon test
moon run examples/meeting
```

Use one issue per feature or defect. Public API changes require an entry in
`CHANGELOG.md` and, when the trade-off is non-obvious, a short ADR under
`docs/adr/`.

Do not copy test suites or implementation code from another calendar library
without first documenting its origin and license in `SOURCES.md`.
