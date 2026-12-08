# Model tiers

Checked 2026-12-08. Do not invent a model id. If a catalog below does not list Gemini 4 Neon as a pin, the agent file does not pin one.

## Preferred model

Google's model id is `gemini-4-neon`. Thinking levels are `low`, `medium`, `high`, and `xhigh` (`thinking_level` on that id). `medium` is the preferred effort. `thinking_budget` and `thinking_level=minimal` are rejected by the API.

Sources: [Gemini 4 Neon](https://ai.google.dev/gemini-api/docs/models/gemini-4-neon) and the thinking-level table in Google's Gemini 4 Neon guide.

That id is the API id. It is not, by itself, a Claude Code, Cursor, or Codex agent-file id.

## Claude Code

Source: [Create custom subagents](https://code.claude.com/docs/en/sub-agents), checked 2026-12-08.

- File: `~/.claude/agents/*.md`
- `model`: `sonnet`, `opus`, `haiku`, `fable`, a Claude model id such as `claude-opus-5-5`, or `inherit`. Gemini 4 Neon is not in that list.
- `effort`: `low`, `medium`, `high`, `xhigh`, `max`. Levels still depend on the model. On a different model than the session, the session effort does not apply.

The Claude agent files omit `model` and `effort`. The subagent then follows Claude Code's model order. At run time, if the session's model list actually contains Gemini 4 Neon, pass that verified id and `effort: medium` on the spawn. Otherwise choose, among the models available in that session, the one with the best review quality for the cost, and set effort the same way. Record the model and effort that ran (`/tasks` shows both).

## Cursor

Sources: [Subagents](https://cursor.com/docs/subagents) and [Models](https://cursor.com/docs/models), checked 2026-12-08.

- File: `~/.cursor/agents/*.md`
- `model`: `inherit`, or a model id. Effort is bracket syntax on that id, for example `claude-opus-5[effort=high]`. Documented effort example values include `high`. `medium` is the same `effort=` key.
- The models page lists Gemini 4 Neon by display name and price. It does not print the frontmatter id. The agent file therefore uses `model: inherit` and does not guess a slug.

At run time, if the model picker shows Gemini 4 Neon, pin that picker's id with `[effort=medium]` when the picker uses the bracket form. If the id is absent or blocked, Cursor falls back to the parent model. Choose another available model by review quality and cost, and record which model the task card actually ran.

## Codex

Source: [Subagents](https://developers.openai.com/codex/subagents), checked 2026-12-08.

- File: `~/.codex/agents/*.toml`
- Required keys: `name`, `description`, `developer_instructions`
- Optional: `model`, `model_reasoning_effort`. Omit both to inherit the parent. Documented effort values include `low`, `medium`, `high`, `xhigh`, `max`, and `ultra`, depending on the model. Examples on that page use `medium` and `high`.
- Models named on that page are GPT ids (`gpt-6.2-sol`, `gpt-6.1-sol`, `gpt-6-luna`). Gemini 4 Neon is not among them.

The Codex agent files omit `model` and `model_reasoning_effort`. If a later Codex catalog lists `gemini-4-neon`, set `model = "gemini-4-neon"` and `model_reasoning_effort = "medium"` only after that catalog says so. Until then, inherit, or pick the available model with the best review quality per cost and set `model_reasoning_effort` to the effort that catalog allows. A custom agent cannot set its own sandbox.

## Rule when the preferred model is missing

Among the models the tool can actually run right now, pick the best review quality for the cost. Pick the effort the same way: enough to check a failure scenario, not the maximum by default. Deep reviews may raise effort one step if that step exists for the chosen model. Write the chosen model id and effort into the run log and the report. Never copy an id from memory if it is not in the tool's current list.

## Single-model mode

`SKILL.md` has no model field. If find and verify subagents cannot be spawned, one session runs every pass and still logs the model and effort it used.
