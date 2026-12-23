# Appearance

Customize the panel in [theme.toml](configuration.md#files). The following
is the default theme. Any individual setting can be overridden without
copying the rest of the file.

## Window

```toml
[window]
width = 640
corner_radius = 14
border_width = 1
border_color = "#333333"
background = "#000000"
opacity = 0.98
blur = false
shadow = true
padding = 8
```

Width includes padding and border. Keep the panel within the visible
screen even if the requested width or result count would exceed it.
Opacity applies to the background, not the labels or icons. Blur affects
the content behind the panel.

## Input and results

```toml
[input]
font = "system"
font_size = 24
text_color = "#CCCCCC"
placeholder = ""
height = 44
show_icon = false

[results]
font = "system"
font_size = 16
text_color = "#AAAAAA"
secondary_color = "#777777"
row_height = 34
icon_size = 24
show_icons = true
show_category = false
spacing = 2

[selection]
background = "#191919"
text_color = "#FFFFFF"
corner_radius = 8
```

Show at most one secondary label on the right, in this order:

1. When results share a title, distinguish them by location or category,
   or by key for folders with the same path.
2. Show the [app aliases or folder key](shortcuts.md#explicit-shortcuts).
3. If `show_category` is on, show the type, such as Application or
   System Settings. Otherwise leave the space to the title.

Let the secondary label use spare title space. If folder keys for the
same path don't fit, shorten their shared prefix first so the differing
text stays visible. Hiding icons reclaims their space. Selection styling
follows the highlighted row.

## Values

Use points for dimensions and font sizes, quoted `#RRGGBB` values for
colors, and 0 through 1 for background opacity. Sizes must be positive;
padding, spacing, border widths and corner radii may be zero but not
negative. `"system"` is the macOS system font, and the fallback for a
face that is not installed. Expand row and input heights as needed to
avoid clipping the chosen font.

## Layout

The panel has one input above the results. Between them, show a single
message only when needed, in the results font and `secondary_color`.
In order of priority:

1. A [power or session confirmation](system.md#power-and-session).
2. An [action error](launcher.md#choosing-a-result).
3. A [configuration error](configuration.md#editing-and-recovery).
4. [Shortcut instructions or a Login Items message](configuration.md#general).

Changing the query or closing the panel clears confirmations and
action errors.

One theme applies whether the system appearance is light or dark. No
theme editor, custom widgets, or executable theme files.
