# Working on mini

mini is a keyboard launcher for macOS. Its behavior and appearance are
configured in files, without a preferences window.

## Commands

- **Every gate:** `./check`. Send its output to a file to read its exit
  status: `./check | tail` exits with `tail`'s.
- **The app:** `./build-app` builds `build/mini.app`, signed for this Mac
  only.

## Directory structure

- What mini does, one file per feature: `docs/spec/`
- Why it is built as it is, by topic: `docs/design/`

## Specs and decisions

- Before implementing or reviewing a change, read the feature's file in
  [docs/spec](docs/spec/README.md), its "Engineering decisions" section,
  and the topics in [docs/design](docs/design/README.md) the change
  touches.
- A decision records a constraint. Keep to the constraint. The design
  that meets it today can be replaced by another that meets it.
- When a change makes a spec, a decision, or a comment untrue, correct
  it in the same change.
- Write down a new decision when it is consequential and the code cannot
  show its reason.
  [The spec's conventions](docs/spec/README.md#engineering-decisions)
  say where and how.

## Comments

Code says what it does through its names, its types, and its structure. A
comment is for what those cannot say.

- **A comment never restates the code.** Most functions need none, and
  the comments around a piece of code are no reason to give it one.
- **A comment never excuses the code.** When code needs a comment to be
  followed, rename or restructure it. When a comment explains away a
  workaround or a complication mini could do without, remove that
  instead. When something outside mini forces it, say what does, and
  what would let it go.
- **A constraint the code cannot show goes beside the code**, in a line
  or two: who owns a thing and how long it lives, which thread may call
  a function, an order that must hold, an invariant, a limit of an API
  mini calls, what a test's case is there to prove.
- **A decision goes in the engineering documentation**, not in a
  comment. The code keeps at most a line that names the constraint, or
  points there.
- **Never invent a reason.** Where the reason for existing code is not
  known, say that it is not.
