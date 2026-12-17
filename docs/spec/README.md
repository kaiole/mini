# mini — Product Specification

mini is a personal macOS launcher for people who want to stay on the
keyboard and keep their preferences in dotfiles. Type a few letters to
focus an app, open a specific settings pane, or run a small set of system
commands. The launcher stays out of sight between uses.

This spec is the source of truth for behavior. Any change to the feature
set is made here first.

## Files

One file for each feature.

| File | What it covers |
|------|----------------|
| [Launcher](launcher.md#launcher) | Opening, keyboard interaction, focus, dismissal and responsiveness |
| [Search](search.md#search) | Matching, ranking and launching apps |
| [Explicit shortcuts](shortcuts.md#explicit-shortcuts) | App aliases and opt-in folders |
| [System Settings](settings.md#system-settings) | Opening specific panes |
| [System commands](system.md#system-commands) | Power, session and Trash |
| [Caffeine](caffeine.md#caffeine) | Idle sleep prevention, on or off |
| [Configuration](configuration.md#configuration) | Dotfiles, defaults, live reload and errors |
| [Appearance](appearance.md#appearance) | Theme properties and layout |

## Scope

mini is not a general file finder or an application manager. No
calculator, web search, clipboard history, plugin system, or contextual
action menus. Caffeine is the only system toggle. Using mini requires
neither a network connection nor an account.

## Platform

mini supports macOS 26 and no earlier release. It is built for its
user's own Mac, outside the App Store and the sandbox, and may call a
macOS interface Apple does not document where no documented one does
the job. A command or destination whose interface this Mac lacks is
not offered.

mini asks for no macOS permission at launch. A command that needs one
asks when it is first used, and a refusal is an
[action error](launcher.md#choosing-a-result).

## Keeping this spec

Before changing how a feature behaves:

- Read the feature's file, with its engineering decisions (see
  [Engineering decisions](#engineering-decisions)).
- Search this folder for the feature's name. A rule about two features
  is written once, and it may be in the other feature's file.

When writing a rule:

- Write it once.
- A rule about two features goes in one of their files, with a line in
  the other that links to it.
- A reference to another file is a link to the file and its heading.
  "Above" and "below" are only for the same file.
- A new file gets a row in the table above. A file whose rules grow
  past about 150 lines is split by topic.

`./check` fails when a link leads nowhere, and when a file here is
missing from the table.

## Engineering decisions

The rules in this spec say what mini must do. An engineering
decision says why mini is built in a particular way to do it, where
a competent engineer without the reason could replace the design with
something that looks simpler and is subtly wrong.

Where one goes:

- A decision about one feature goes at the end of that feature's file,
  under `## Engineering decisions`, with a subheading for each where
  that helps. Most files need no such section, and it does not count
  toward the file's 150 lines.
- A decision that cuts across features goes in
  [docs/design](../design/README.md), by topic. A feature's file links
  to it and does not repeat it. A section that grows long has usually
  outgrown its feature, and moves there.
- A rule that every change must follow goes in
  [AGENTS.md](../../AGENTS.md), with a link to its reason.
- A constraint on a few lines of code stays in a comment beside them
  (see [AGENTS.md](../../AGENTS.md#comments)).

What one says, in plain prose and in no fixed form:

- What was decided, and the problem or the constraint behind it.
- Why the simpler or more obvious design is not enough, where there is
  one.
- What must stay true if the code changes.

How it stands beside the rules:

- A decision is a means, not a requirement. A rule changes only when
  the product does, and here first. A decision can be replaced by any
  design that keeps the rules and meets the same constraint.
- A decision adds no behavior. When its text needs something the user
  sees that no rule states, the rule is missing, and is added as any
  change to behavior is.
- It gives the reasoning that holds now, not how it was reached. A
  change that makes it untrue rewrites or removes it in the same change;
  nothing is kept for the record.
- It gives only a reason that is known. One that is inferred says so.

`./check` fails when a file in `docs/design` is missing from
[its table](../design/README.md).
