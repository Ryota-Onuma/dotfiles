# Model tiers

Do not invent a model id. If a catalog below does not list Gemini 4 Neon as a pin, the agent file does not pin one.

## Preferred model

Google's model id is `gemini-4-neon`. Thinking levels are `low`, `medium`, `high`, and `xhigh` (`thinking_level` on that id). `medium` is the preferred effort. `thinking_budget` and `thinking_level=minimal` are rejected by the API.

Sources: [Gemini 4 Neon](https://ai.google.dev/gemini-api/docs/models/gemini-4-neon) and the thinking-level table in Google's Gemini 4 Neon guide.

That id is the API id. It is not, by itself, a Claude Code or Cursor agent-file id.

## Claude Code

Source: [Create custom subagents](https://code.claude.com/docs/en/sub-agents).

- File: `~/.claude/agents/*.md`
- `model`: `sonnet`, `opus`, `haiku`, `fable`, a Claude model id such as `claude-opus-5-5`, or `inherit`. Gemini 4 Neon is not in that list.
- `effort`: `low`, `medium`, `high`, `xhigh`, `max`. Levels still depend on the model. On a different model than the session, the session effort does not apply.

The Claude agent files omit `model` and `effort`. The subagent then follows Claude Code's model order. At run time, if the session's model list actually contains Gemini 4 Neon, pass that verified id and `effort: medium` on the spawn. Otherwise choose, among the models available in that session, the one with the best review quality for the cost, and set effort the same way. Record the model and effort that ran (`/tasks` shows both).

## Cursor

Sources: [Subagents](https://cursor.com/docs/subagents) and [Models](https://cursor.com/docs/models).

- File: `~/.cursor/agents/*.md`
- `model`: `inherit`, or a model id. Effort is bracket syntax on that id, for example `claude-opus-5[effort=high]`. Documented effort example values include `high`. `medium` is the same `effort=` key.
- The models page lists Gemini 4 Neon by display name and price. It does not print the frontmatter id. The agent file therefore uses `model: inherit` and does not guess a slug.

At run time, if the model picker shows Gemini 4 Neon, pin that picker's id with `[effort=medium]` when the picker uses the bracket form. If the id is absent or blocked, Cursor falls back to the parent model. Choose another available model by review quality and cost, and record which model the task card actually ran.

## Deep verify

Quick and Standard may keep find and verify on one vendor.

When the gate depth is Deep, verify runs on a model from a different vendor than the model that actually ran find. Pick it at run time from the models the tool can run, by review quality for the cost. Do not store that id in an agent file. The vendor is the provider shown for that live catalog entry.

Find may still use the preferred model when the session actually has it. Verify does not stay on that vendor just because it was the preferred pick for find. If the session has no model from another vendor, write that down and verify with the best model that is available. Do not invent a second vendor.

## Rule when the preferred model is missing

Among the models the tool can actually run right now, pick the best review quality for the cost. Pick the effort the same way: enough to check a failure scenario, not the maximum by default. Deep reviews may raise effort one step if that step exists for the chosen model. Write the chosen model id and effort into the run log and the report. Never copy an id from memory if it is not in the tool's current list.

## Single-model mode

`SKILL.md` has no model field. If find and verify subagents cannot be spawned, one session runs every pass and still logs the model and effort it used. A Deep review in that session cannot move verify onto another vendor. Record that the split did not happen. Do not invent a second model id.
