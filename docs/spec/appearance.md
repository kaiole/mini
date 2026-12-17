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
border_color = "#313244"
background = "#11111B"
opacity = 0.98
blur = false
shadow = true
padding = 12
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
text_color = "#CDD6F4"
placeholder = ""
height = 56
show_icon = false

[results]
font = "system"
font_size = 16
text_color = "#CDD6F4"
secondary_color = "#6C7086"
row_height = 44
icon_size = 24
show_icons = true
show_category = false
spacing = 4

[selection]
background = "#313244"
text_color = "#CBA6F7"
corner_radius = 8
```

Hiding icons or categories reclaims their space. Categories are optional
type labels such as Application or System Settings. Turning them off
must not hide information needed to distinguish targets or understand
what an action will do: when two results for a query share a title, both
show their category or location whatever `show_category` says.
Selection styling follows the highlighted row.

## Values

Use points for dimensions and font sizes, quoted `#RRGGBB` values for
colors, and 0 through 1 for background opacity. Sizes must be positive;
padding, spacing, border widths and corner radii may be zero but not
negative. `"system"` is the macOS system font, and the fallback for a
face that is not installed. Expand row and input heights as needed to
avoid clipping the chosen font.

## Layout

The layout stays fixed: one input and a list beneath it. Between them a
message line appears only while mini has something to say: an
[action error](launcher.md#choosing-a-result), a
[configuration diagnostic](configuration.md#editing-and-recovery), or
[instructions about the shortcut](configuration.md#general). It holds one
message, in the results font and `secondary_color`. An action error
shows until the query changes or the panel closes; otherwise the
diagnostic or the instructions show.

One theme applies whether the system appearance is light or dark. No
theme editor, custom widgets, or executable theme files.
