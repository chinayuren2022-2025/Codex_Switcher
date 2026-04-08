# Contributing

## Scope

This project is intentionally small:

- profile switching for Codex on Windows
- profile templates for common providers
- lightweight helper scripts and documentation

Please keep changes focused on those goals.

## Development Notes

- PowerShell scripts should stay ASCII-first unless Unicode is required
- Do not commit personal `auth.json`, tokens, or private keys
- Do not commit local `history.jsonl` or `state.json`
- Prefer generic sample profiles over personal machine-specific profiles

## Pull Requests

Before opening a PR:

1. Verify the scripts still run in PowerShell on Windows
2. Keep README changes in both `README.md` and `README.en.md` when relevant
3. Avoid introducing secrets into profile examples

## Reporting Issues

When reporting a bug, include:

- Windows version
- PowerShell version
- Codex Desktop / CLI version
- whether you are using internal or external profiles
