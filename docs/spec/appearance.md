# Appearance

Customize the panel in [theme.toml](configuration.md#files). The following
is the default theme. Any individual setting can be overridden without
copying the rest of the file.

## Window

```toml
[window]
width = 640
position = 0.2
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
`position` is the distance from the visible top edge as a fraction of the
visible height (0 through 1). Leave room for at least one result when
possible, even before typing. Keep the top fixed as results come and go.

Opacity applies to the background, not the labels or icons. An eight-digit
background replaces the default opacity; an explicit `opacity` multiplies
its alpha. Blur affects the content behind the panel.

## Input and results

```toml
[input]
font = "system"
font_size = 24
text_color = "#CCCCCC"
placeholder = ""
height = 44
show_icon = false
prompt = ""
prompt_spacing = 10
background = "#00000000"
border_width = 0
border_color = "#333333"
corner_radius = 0
padding = 0
margin_bottom = 0

[results]
font = "system"
font_size = 16
text_color = "#AAAAAA"
secondary_color = "#777777"
row_height = 34
icon_size = 24
show_icons = true
show_category = false
scrollbar = "system"
spacing = 2
padding = 10
icon_spacing = 10

[selection]
background = "#191919"
text_color = "#FFFFFF"
corner_radius = 8
border_width = 0
border_color = "#333333"
```

A nonempty single-line `prompt` (for example `"❯"` or `"run:"`) replaces the search
icon and stays beside the query as you type. It uses the input font.
`prompt_color` and `prompt_spacing` apply to either prefix. With neither,
the field takes the full available width. Long prompts yield space to
the query. The prompt is not part of the query or placeholder.

Align the placeholder with the text it replaces. Truncate it at the
end if it doesn't fit. Keep the caret visible when a theme change
resizes the field.

Input and result `padding` are horizontal, inside the border. Input
`margin_bottom` adds space before a message or results, not below an
empty input. `icon_spacing` separates visible result icons from titles.
The selection border draws inside the row without shifting its contents.
Limit input and selection borders to half the height of the unbordered
control. Reduce excessive horizontal padding and gaps to leave room for
text. Reduce excessive window padding and borders before they crowd
out the contents. Shrink the input, row height and spacing as needed
to fit one result, keeping enough height for the text and icons.

These optional colors follow other settings until overridden:

| Setting | Defaults to |
|---|---|
| `input.placeholder_color` | `results.secondary_color` |
| `input.prompt_color`, `input.cursor_color` | `input.text_color` |
| `selection.secondary_color` | `results.secondary_color` |

Show at most one secondary label on the right, in this order:

1. When results share a title, distinguish them by location or category,
   or by key for folders with the same path. Include the category when
   an app and a discovered folder share both title and parent.
2. Show the [app aliases or folder key](shortcuts.md#explicit-shortcuts),
   or the parent path for a [discovered folder](search.md#discovered-folders).
3. If `show_category` is on, show the type, such as Application or
   System Settings. Otherwise leave the space to the title.

Let the secondary label use spare title space. If folder keys for the
same path or locations for the same title don't fit, shorten their
shared prefix first so the differing text stays visible. Shorten a
category to its initial if needed beside an abbreviated location.
Truncate folder titles in the middle. Hiding icons reclaims their
space. Selection styling follows the highlighted row.

`scrollbar` sets the appearance of the results scrollbar. Use `"system"`
for the standard overlay, which follows changes to the macOS scroll bar
preference. Use `"light"` on dark backgrounds or `"dark"` on light ones.
Both keep the overlay even if the system switches to always showing
scroll bars. `"hidden"` hides the scrollbar without disabling scrolling
or keyboard navigation.

## Values

Use points for dimensions and font sizes. Colors are quoted `#RRGGBB`
or `#RRGGBBAA` (alpha from `00` transparent to `FF` opaque). Background
opacity ranges from 0 through 1. Sizes must be positive; padding, margins,
spacing, border widths and corner radii may be zero but not negative.

`"system"` is the macOS system font and the fallback for a face that
is not installed. Omit `font_weight` to keep the named face. In either
`[input]` or `[results]`, request a weight with `"light"`, `"regular"`,
`"medium"`, `"semibold"` or `"bold"`. Let macOS match the weight within
that family. Expand row and input heights as needed to avoid clipping
the chosen font.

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

## Engineering decisions

### A separate placeholder

On macOS 26, AppKit's single-line text field uses a fixed baseline for
the placeholder. With 22-point Menlo Bold it clipped the tops of the
letters while the field editor drew the same text correctly. Turning
off single-line mode allowed pasted line breaks into the query. Keep
native single-line editing and put a noninteractive label behind the
transparent field, with the same font and frame. Expose the placeholder
to accessibility clients through the field, not as another label.
