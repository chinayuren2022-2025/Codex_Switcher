# Codex Switcher

A Windows-oriented Codex profile switching toolkit.

The goal is not to create a separate `CODEX_HOME` for every account. Instead, it lets you switch model/provider settings while keeping a shared `~/.codex` session pool whenever possible.

[中文 README](./README.md)

## Features

- One unified script for managing multiple Codex profiles
- Interactive menu, direct CLI switching, and switch history
- Supports both internal profiles and external profile directories
- Per-profile environment variable management
- Keeps a shared `~/.codex/sessions` history pool
- Includes sample profiles for OpenAI Cloud, Ollama `gpt-oss:20b`, and Ollama `gpt-oss:20b-codex`

## Repository Layout

```text
Codex_Switcher/
├─ profiles/                # Sample profile templates
├─ scripts/                 # Main switcher, helper scripts, installer
├─ examples/                # External profile examples
├─ README.md
└─ README.en.md
```

## How It Works

Switching only updates:

- `~/.codex/config.toml`
- `~/.codex/auth.json` (optional)
- profile-specific environment variables

It does not split:

- `~/.codex/sessions`
- `~/.codex/archived_sessions`

So your Codex history pool stays in one place even when you switch models or providers.

## Quick Start

1. Clone the repository

```powershell
git clone git@github.com:<your-account>/Codex_Switcher.git
cd Codex_Switcher
```

2. Install sample profiles into your local `~/.codex/profiles`

```powershell
.\scripts\install-example-profiles.ps1
```

3. Open the interactive menu

```powershell
.\scripts\codex-profile.ps1
```

4. Or switch directly

```powershell
.\scripts\switch-to-openai-cloud.cmd
.\scripts\switch-to-ollama-gpt-oss-20b.cmd
.\scripts\switch-to-ollama-gpt-oss-20b-codex.cmd
```

## Main Commands

```powershell
.\scripts\codex-profile.ps1 list
.\scripts\codex-profile.ps1 current
.\scripts\codex-profile.ps1 history 20
.\scripts\codex-profile.ps1 switch <profile-name>
.\scripts\codex-profile.ps1 save <profile-name>
```

## Sample Profiles

### `openai-cloud`

- Intended for OpenAI / ChatGPT login-based usage
- This repository does not ship any `auth.json`
- After logging in locally, you can save your own auth snapshot with `save`

### `ollama-gpt-oss-20b`

- provider: `ollama`
- model: `gpt-oss:20b`
- default `base_url`: `http://localhost:11434/v1`

### `ollama-gpt-oss-20b-codex`

- provider: `ollama`
- model: `gpt-oss:20b-codex`

## External Profiles

If you want a profile to point at another directory, see [examples/external-profile/profile.json.example](./examples/external-profile/profile.json.example):

```json
{
  "name": "my-profile",
  "description": "My external profile",
  "source_dir": "D:\\my-codex-profile",
  "capture_auth_on_leave": false,
  "clear_auth_on_activate": false,
  "env": {}
}
```

When `source_dir` is set, the switcher uses that directory as the underlying profile data directory.

## Security Notes

- Do not commit real `auth.json`, tokens, or private API keys
- Do not commit your local `history.jsonl` or `state.json`
- Prefer storing environment variable names instead of plaintext secrets

## Compatibility

- Windows PowerShell / PowerShell 7
- Codex Desktop / Codex CLI
- Ollama local OpenAI-compatible API

## License

[MIT](./LICENSE)
