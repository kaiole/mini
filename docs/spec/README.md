# Product specification

mini launches apps, opens System Settings pages and configured folders,
and runs a small set of system commands. It works offline without an
account. See [project scope](../../CONTRIBUTING.md#scope) for exclusions.

## Files

| Feature | Behavior |
|---|---|
| [Launcher](launcher.md#launcher) | Opening, selection, focus, dismissal and responsiveness |
| [Search](search.md#search) | Matching, ranking, applications and folder discovery |
| [Explicit shortcuts](shortcuts.md#explicit-shortcuts) | App aliases and folder shortcuts |
| [System Settings](settings.md#system-settings) | Opening specific panes |
| [System commands](system.md#system-commands) | Power, session and Trash |
| [Caffeine](caffeine.md#caffeine) | Preventing idle sleep |
| [Configuration](configuration.md#configuration) | Dotfiles, defaults, live reload and errors |
| [Appearance](appearance.md#appearance) | Theme and layout |

## Platform

mini supports macOS 26. It runs outside the App Store and the sandbox.
Where no documented interface works, mini may use an undocumented one.
Hide commands and destinations that the Mac doesn't support.

Never request macOS permissions at launch. Ask when a command first
needs permission and report a refusal as an
[action error](launcher.md#choosing-a-result).

## Keeping this spec

This spec defines intended behavior. Update it before changing behavior.
Check related features for shared rules. State each rule once and link
to its heading from other files.

Keep one file per feature. Split long specs by topic at about 150 lines
of rules, excluding engineering decisions. Add new files to the table.
`./check` verifies local links and the spec and design indexes.

## Engineering decisions

Record a decision when the code alone can't explain a consequential
constraint. State the problem, why the obvious alternative falls short
and what a replacement must preserve. Keep only current reasoning;
distinguish observations from assumptions.

- For one feature, use an **Engineering decisions** section at the end
  of its spec. Keep user-visible behavior in the rules above it.
- For shared decisions, use [docs/design](../design/README.md) and link
  to the relevant topic from each feature.
- Put project-wide instructions in [AGENTS.md](../../AGENTS.md) and
  local constraints in [comments](../../AGENTS.md#comments).
