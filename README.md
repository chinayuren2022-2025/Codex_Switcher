# Codex Switcher

一个面向 Windows 的 Codex profile 切换工具集。

它的目标不是给每个账号单独建一套 `CODEX_HOME`，而是在尽量保留同一个 `~/.codex` 会话池的前提下，快速切换不同的模型配置、provider 配置，以及可选的认证快照。

[English README](./README.en.md)

## 特性

- 用一个统一脚本管理多个 Codex profile
- 支持交互式菜单切换、命令行切换、历史记录查看
- 支持内部 profile 和外部目录 profile
- 支持为不同 profile 设置环境变量
- 保留共享的 `~/.codex/sessions` 历史池
- 自带 OpenAI Cloud、Ollama `gpt-oss:20b`、Ollama `gpt-oss:20b-codex` 示例

## 仓库结构

```text
Codex_Switcher/
├─ profiles/                # 示例 profile 模板
├─ scripts/                 # 主脚本、辅助切换脚本、安装脚本
├─ examples/                # 外部 profile 示例
├─ README.md
└─ README.en.md
```

## 核心思路

切换时只更新：

- `~/.codex/config.toml`
- `~/.codex/auth.json`（可选）
- 当前 profile 对应的环境变量

不拆分：

- `~/.codex/sessions`
- `~/.codex/archived_sessions`

这意味着你切换 provider 或模型后，Codex 的历史池仍然在同一个地方。

## 快速开始

1. 克隆仓库

```powershell
git clone git@github.com:<your-account>/Codex_Switcher.git
cd Codex_Switcher
```

2. 安装示例 profile 到本机 `~/.codex/profiles`

```powershell
.\scripts\install-example-profiles.ps1
```

3. 使用交互菜单

```powershell
.\scripts\codex-profile.ps1
```

4. 或直接切换

```powershell
.\scripts\switch-to-openai-cloud.cmd
.\scripts\switch-to-ollama-gpt-oss-20b.cmd
.\scripts\switch-to-ollama-gpt-oss-20b-codex.cmd
```

## 主命令

```powershell
.\scripts\codex-profile.ps1 list
.\scripts\codex-profile.ps1 current
.\scripts\codex-profile.ps1 history 20
.\scripts\codex-profile.ps1 switch <profile-name>
.\scripts\codex-profile.ps1 save <profile-name>
```

## 示例 profile

### `openai-cloud`

- 用于官方 OpenAI / ChatGPT 登录态
- 仓库不包含任何 `auth.json`
- 你可以在本机登录后，再通过 `save` 命令保存当前 auth 快照

### `ollama-gpt-oss-20b`

- provider: `ollama`
- model: `gpt-oss:20b`
- 默认 `base_url`: `http://localhost:11434/v1`

### `ollama-gpt-oss-20b-codex`

- provider: `ollama`
- model: `gpt-oss:20b-codex`

## 外部 profile

如果你希望某个 profile 直接绑定到别的目录，可以参考 [examples/external-profile/profile.json.example](./examples/external-profile/profile.json.example) 的结构：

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

当 `source_dir` 存在时，切换器会把这个目录当作 profile 数据目录使用。

## 安全说明

- 不要把真实 `auth.json`、token、私有 API key 提交到仓库
- 不要把自己的 `history.jsonl`、`state.json` 提交到仓库
- 如果你在 profile 里使用环境变量，优先保存变量名而不是明文密钥

## 兼容性

- Windows PowerShell / PowerShell 7
- Codex Desktop / Codex CLI
- Ollama 本地 OpenAI 兼容接口

## License

[MIT](./LICENSE)
