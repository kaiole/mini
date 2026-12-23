# Contributing to mini

Bug fixes and improvements to existing features can go straight to a
pull request. You don't need to open an issue first.

## Reporting a bug

In this repository on GitHub, choose **Issues → New issue → Bug report**.
Include the exact keys or query you used and what mini showed. If a
setting matters, share just the relevant lines, with private paths
removed.

## Proposing a feature

Check [mini's scope](docs/spec/README.md#scope) and search GitHub Issues
for an existing discussion. If there isn't one, open a blank issue.
Describe what you're trying to do and how you'd like it to work. A
short example of what you'd type and what mini would show helps.

Please wait for the maintainer to agree on the feature in the issue
before you start implementing it.

## Making a change

Fork the repository, clone your fork and create a branch from `main`.
You'll need the [build tools](README.md#install), plus Git and
Python 3 for the documentation checks.

Start with the relevant [feature spec](docs/spec/README.md#files),
including its engineering decisions, and any
[design notes](docs/design/README.md) it points to. If you're changing
the intended behavior, update the spec first. Keep the spec and code in
the same pull request. See [AGENTS.md](AGENTS.md) for project conventions.

For example, if `code` finds Xcode ahead of Visual Studio Code:

1. Check the [ranking rules](docs/spec/search.md#order). A word starting
   with `code` should beat a match inside a word.
2. Look at [Search.swift](Sources/MiniCore/Search.swift) and the matching
   case in [SearchTests.swift](Tests/MiniCoreTests/SearchTests.swift).
   Run the search tests with `swift test --filter SearchTests`.
3. If the tests pass but the app still gets it wrong, check what
   [Catalog.swift](Sources/mini/Catalog.swift) passes to search, including
   any configured aliases.

For a bug fix, add a test that reproduces the problem where practical.
To try a change in the app, quit the running copy with `quit mini`, then
[build and open](README.md#build-and-open) the new one. Otherwise the
old copy may just show its panel.

## Submitting a pull request

Run `./check` from the repository root. It checks documentation links,
builds mini and runs the test suite.

Push your branch to your fork and open a pull request against `main`.
Describe the change, link any related issue and say what you tested.
For a System Settings destination, include the macOS version and
[which page actually opened](docs/spec/settings.md#availability).

Maintainers: see [Releasing mini](docs/releasing.md) for the release and
Homebrew steps.
