# Contributing to mini

## Scope

mini is intentionally small. We prioritize speed, reliability and
refinements to existing features. Bug fixes and improvements can go
straight to a pull request.

The following are permanently out of scope. Please don't open issues
or pull requests proposing them:

- AI and LLM integrations
- Web search, bookmarks and URL shortcuts
- Calculators, currency and unit converters
- Clipboard history, snippets and text expansion
- General file search and indexing
- Window management, application management and app-specific actions
- Scripts, workflows, automation and custom commands
- Plugins and extensions
- System toggles beyond [Caffeine](docs/spec/caffeine.md)
- Built-in productivity tools, emoji pickers and color pickers
- Accounts, cloud sync and telemetry
- Graphical preferences, setup wizards, Dock and menu bar icons
- Contextual action menus
- Ads and sponsored results

## Proposing a feature

For other feature proposals, search GitHub Issues first. If there's no
existing discussion, open an issue describing what you'd type and what
mini should do. Wait for maintainer agreement before writing code.

## Reporting a bug

Choose **Issues → New issue → Bug report** on GitHub. Include the exact
keys or query, what you expected and what mini showed. Share only the
relevant configuration lines and remove private paths.

## Making a change

You'll need the [build tools](README.md#install), Git and Python 3.

1. Create a branch from `main` in your fork.
2. Read the relevant [feature spec](docs/spec/README.md#files),
   engineering decisions and [project conventions](AGENTS.md).
   If behavior changes, update the spec first and include it in the
   same pull request.
3. For a bug fix, add a regression test where practical. For example,
   run `swift test --filter SearchTests` to check [search](Sources/MiniCore/Search.swift)
   against [its tests](Tests/MiniCoreTests/SearchTests.swift). To try the
   app, [build and open it](README.md#build-from-source).
4. Run `./check` from the repository root to check documentation links,
   build mini and run the tests.
5. Open a pull request against `main`. Describe the change, link related
   issues and say what you tested. For System Settings changes, include
   the macOS version and [which page opened](docs/spec/settings.md#availability).

Maintainers: see [Releasing mini](docs/releasing.md).
