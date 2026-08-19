# OSC2026 acceptance self-check

This checklist records repository evidence. Platform publication and contest
administration remain external steps and must not be inferred from a passing
local build.

## Repository and engineering

- [x] MoonBit is the primary implementation language.
- [x] The GitHub repository is public and uses `main` as its default branch.
- [x] `README.mbt.md` documents purpose, installation, examples, CLI usage and
  functional boundaries in English and Chinese.
- [x] `LICENSE` contains the OSI-approved Apache-2.0 license.
- [x] `SOURCES.md` records specifications, algorithm attribution and asset
  provenance.
- [x] A runnable library example and CLI fixture are included.
- [x] CI checks formatting, checking, building and testing all four supported
  targets, then packages the module and exercises the native CLI.
- [x] Architecture, compatibility, limitations, security, contribution and
  change documentation are included.
- [x] The ecosystem comparison explains overlap and distinct scope.
- [x] Tests exercise parser and recurrence resource limits, malformed input,
  generic unsupported-component preservation and semantic behavior.

## Reproducible verification

Run from a clean checkout:

```bash
moon update
moon info
moon fmt --check
moon check --target all --deny-warn
moon build --target all
moon test --target all --deny-warn
moon run examples/meeting
moon run cmd/main -- validate examples/fixtures/team-calendar.ics --strict
moon package --list
```

Expected CLI validation summary:

```text
valid: 2 event(s)
```

## External submission steps

- [ ] Publish the intended version to `mooncakes.io` and verify installation in
  a clean consumer module.
- [ ] Create or update the public GitLink mirror and verify that its default
  branch and commit history match GitHub.
- [ ] Link the proposal and map each promised feature to implementation, tests
  and documentation.
- [ ] Attach public CI, release and package-page links to the acceptance
  submission.

The unchecked items are deliberately not marked complete by repository-only
automation.
