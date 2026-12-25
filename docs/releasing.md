# Releasing mini

mini ships as source. The Homebrew formula builds and signs the app on
the user's Mac. Don't upload the locally signed app as a release asset.

## Prepare the release

1. Set `CFBundleShortVersionString` in `Resources/Info.plist` to the new
   `major.minor.patch` version and increment `CFBundleVersion` for each
   release. Merge the changes into `main` and wait for Check to pass.
2. From a clean checkout of that commit, run `./check` and `./build-app`.
   Quit any running copy, then `open build/mini.app`. Check that the
   shortcut, settings search, login item and `quit mini` work. For
   `disk space`, verify that Storage opens, not just General.
3. Tag that commit and check the formula before pushing the tag:

```sh
version=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
git tag -a "v$version" -m "mini $version"
./packaging/formula > build/mini.rb && ruby -c build/mini.rb
```

If the check passes, run `git push origin "v$version"` and wait for
Check on the tag. Draft the [GitHub release](https://github.com/kaiole/mini/releases/new)
with a summary of changes and any upgrade instructions. Link to the
configuration reference at the new tag, not `main`.

## Update Homebrew

The public tap is `kaiole/homebrew-tap`. The formula pins the tag and
its exact commit. Never move a published tag; cut a new version instead.

In a sibling checkout of the tap, create `Formula/` if needed and copy
`build/mini.rb` to `Formula/mini.rb`. Commit it on a branch. On a test
Mac without a previous mini installation or tap, run:

```sh
brew tap kaiole/tap "file://$PWD"
brew install kaiole/tap/mini
brew audit kaiole/tap/mini
brew test kaiole/tap/mini
mini
```

Run these commands from the tap checkout. Quit mini, uninstall it with
`brew uninstall kaiole/tap/mini` and run `brew untap kaiole/tap` before
testing the public install.

Push the tested formula to the tap. Verify the [install instructions](../README.md#homebrew)
on a clean Mac. On a Mac with the previous Homebrew release, quit mini,
run `brew upgrade kaiole/tap/mini` and `brew test kaiole/tap/mini`, then
run `mini`. Check that existing shortcuts and the login item still work.

Once the tap ships the new version, publish the GitHub release and
point the Homebrew reference in [Configuration](../README.md#configuration)
on `main` to the new tag. Try the example with the Homebrew build.
