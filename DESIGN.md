---
name: Lyskant
description: A native Mac app that turns an RGB mousepad's edge light into quiet, meaningful signals.
colors:
  slate-ground: "#0d1117"
  slate-raised: "#121821"
  slate-pressed: "#18202b"
  slate-well: "#0a0e14"
  hairline: "rgb(150 172 198 / 0.11)"
  hairline-strong: "rgb(150 172 198 / 0.2)"
  frost-text: "#e6ecf2"
  fog-muted: "#95a2b2"
  steel-label: "#8391a2"
  emitted-cyan: "#5ee6ff"
  verified-green: "#7dffa6"
typography:
  display:
    fontFamily: "Geist, -apple-system, system-ui, sans-serif"
    fontSize: "clamp(40px, 4.7vw, 66px)"
    fontWeight: 650
    lineHeight: 1
    letterSpacing: "-0.04em"
    fontFeature: "\"ss01\", \"cv11\""
  headline:
    fontFamily: "Geist, -apple-system, system-ui, sans-serif"
    fontSize: "clamp(32px, 4.2vw, 54px)"
    fontWeight: 650
    lineHeight: 1.02
    letterSpacing: "-0.03em"
  title:
    fontFamily: "Geist, -apple-system, system-ui, sans-serif"
    fontSize: "17px"
    fontWeight: 600
    letterSpacing: "-0.01em"
  body:
    fontFamily: "Geist, -apple-system, system-ui, sans-serif"
    fontSize: "17px"
    fontWeight: 400
    lineHeight: 1.55
    fontFeature: "\"ss01\", \"cv11\""
  lede:
    fontFamily: "Geist, -apple-system, system-ui, sans-serif"
    fontSize: "clamp(17px, 1.5vw, 19px)"
    fontWeight: 400
    lineHeight: 1.55
  figure:
    fontFamily: "Geist, -apple-system, system-ui, sans-serif"
    fontSize: "22px"
    fontWeight: 600
    letterSpacing: "-0.02em"
  label:
    fontFamily: "Geist Mono, ui-monospace, Menlo, monospace"
    fontSize: "11.5px"
    fontWeight: 500
    letterSpacing: "0.1em"
    fontFeature: "\"zero\""
  mono:
    fontFamily: "Geist Mono, ui-monospace, Menlo, monospace"
    fontSize: "12.5px"
    fontWeight: 400
    lineHeight: 1.75
    fontFeature: "\"zero\""
rounded:
  sm: "6px"
  md: "14px"
  pill: "999px"
spacing:
  gutter: "clamp(16px, 4vw, 56px)"
  xs: "6px"
  sm: "12px"
  md: "20px"
  lg: "28px"
  xl: "44px"
  section: "clamp(64px, 9vw, 128px)"
  max: "1240px"
components:
  button-primary:
    backgroundColor: "{colors.frost-text}"
    textColor: "{colors.slate-ground}"
    rounded: "{rounded.pill}"
    padding: "0 22px"
    height: "46px"
  button-ghost:
    backgroundColor: "transparent"
    textColor: "{colors.frost-text}"
    rounded: "{rounded.pill}"
    padding: "0 22px"
    height: "46px"
  button-small:
    backgroundColor: "{colors.frost-text}"
    textColor: "{colors.slate-ground}"
    rounded: "{rounded.pill}"
    padding: "0 16px"
    height: "36px"
  chip:
    backgroundColor: "transparent"
    textColor: "{colors.fog-muted}"
    rounded: "{rounded.pill}"
    padding: "6px 11px 6px 9px"
  chip-active:
    backgroundColor: "{colors.slate-pressed}"
    textColor: "{colors.frost-text}"
    rounded: "{rounded.pill}"
  tag:
    backgroundColor: "transparent"
    textColor: "{colors.fog-muted}"
    typography: "{typography.label}"
    rounded: "{rounded.pill}"
    padding: "3px 9px"
  tag-verified:
    textColor: "{colors.verified-green}"
  terminal:
    backgroundColor: "{colors.slate-well}"
    textColor: "{colors.fog-muted}"
    rounded: "{rounded.md}"
    padding: "16px 18px 18px"
  nav-link:
    textColor: "{colors.fog-muted}"
---

# Design System: Lyskant

This file records the web world (the GitHub Pages site in `docs/`). The native macOS app has its own Liquid Glass panel language and is not governed here.

## Overview

**Creative North Star: "The Lit Instrument"**

Lyskant's web world is a dark engineering bench. The ground is a cool slate laid with a faint 96px drafting grid and fine grain. On it sits one precisely drawn object, the mousepad, and the only saturated colour anywhere is the light it emits. Everything else is cool off-white type, fog-grey prose and hairline rules. The mood is calm, exact and a little alive: the pad breathes and pulses in real time, and the waveforms are typed out in block glyphs.

ASCII is the accent idiom, used throughout and never as a gimmick. Box-drawing characters frame strips of content (`┌ ┐ └ ┘ ──`). Block glyphs (`▁▂▃▄▅▆▇█`) draw each light pattern as a waveform. Real USB IDs and HID packet bytes are set in Geist Mono. Small mono labels are printed onto objects the way part numbers are printed on hardware. The reference points are Linear, Raycast, Vercel, Warp and Teenage Engineering: dense where it carries information, quiet everywhere else.

Layout favours spec strips over cards. Content sits in columns divided by hairlines, in tables, and in terminal panes, not in floating tiles. Depth is reserved for the pad and the product screenshot. Interface chrome stays flat.

**Key Characteristics:**
- Cool slate ground with a drafting grid and grain; dark mode only.
- One emitted accent (cyan), plus per-signal hues that appear only as light or as a signal dot.
- Geist for text, Geist Mono for glyphs, data and labels; both self-hosted.
- ASCII box-drawing and block-glyph waveforms as the recurring ornament.
- Hairline-divided strips and tables instead of cards.
- Live motion with a single springy ease, fully stilled under reduced motion.

## Colors

A near-monochrome cool slate palette where saturation means light.

### Primary
- **Emitted Cyan** (emitted-cyan): the ambient light colour. Used for waveforms, terminal prompts, the focus ring, link underlines on hover, lit schematic nodes and the footer wave. It always reads as light or as a live signal, never as a fill on chrome.

### Tertiary
- **Verified Green** (verified-green): only for the "Verified" status tag, with a translucent green border (`rgb(0 255 60 / 0.35)`). It is a signal, so it follows the light rule.

### Neutral
- **Slate Ground** (slate-ground): the page background, nav glass tint, and text on primary buttons.
- **Slate Raised** (slate-raised): consoles and raised panels, usually at 80% opacity over the grid.
- **Slate Pressed** (slate-pressed): the selected chip's fill.
- **Slate Well** (slate-well): the darker inset of terminal panes.
- **Hairline** (hairline): grid lines, column dividers, row rules and the nav bottom border.
- **Hairline Strong** (hairline-strong): component outlines (console, terminal, chips, tags, ghost buttons) and dashed legend rows.
- **Frost Text** (frost-text): headings, primary text, primary button fill.
- **Fog Muted** (fog-muted): prose, ledes, nav links, inactive controls (6.9:1 on the ground).
- **Steel Label** (steel-label): mono labels, captions, spec lines, table headers (5.6:1 on the ground).

### Named Rules
**The Emitted Light Rule.** The only saturated colour on the page is light: the pad's edge, a waveform, a prompt, a signal dot or a status signal. Buttons, surfaces, headings and borders stay in slate and frost.

**The Signal Colour Is Data Rule.** Each integration's hue (Claude orange, Codex teal, Slack violet, On Air red and so on) comes from the app's real light language. It appears only as an 8px dot (`--c`) or as light on the pad, never as a fill, text colour or theme.

## Typography

**Display Font:** Geist (with -apple-system, system-ui)
**Body Font:** Geist, with stylistic sets `ss01` and `cv11`
**Label/Mono Font:** Geist Mono (with ui-monospace, Menlo), slashed zero on

**Character:** Geist sets tight, confident headlines at weight 650 with strong negative tracking. Geist Mono carries everything that is data: waveforms, hex, USB IDs, commands, labels.

### Hierarchy
- **Display** (650, clamp(40px, 4.7vw, 66px), 1): the hero headline only, balanced wrapping.
- **Headline** (650, clamp(32px, 4.2vw, 54px), 1.02): section headings; the closing headline scales up to clamp(36px, 5.4vw, 76px).
- **Title** (600, 17px): item headings within strips.
- **Body** (400, 17px, 1.55): running text. Section ledes run 18px in Fog Muted, capped near 34em.
- **Lede** (400, clamp(17px, 1.5vw, 19px)): hero subcopy in Fog Muted, max 34em.
- **Figure** (600, 22px, -0.02em): measured numbers in spec lists (19px on narrow screens).
- **Label** (Mono 500, 11.5 to 12px, 0.1em, uppercase): table headers, spec terms, source-group headings.
- **Mono** (Mono 400, 12.5px): spec lines, readouts, schematics, timelines. Terminal code runs 13.5px/1.7.

### Named Rules
**The Mono Means Data Rule.** Geist Mono is for things a machine would print: bytes, IDs, commands, waveforms, part labels. Prose and headings never switch to mono.

**The Label On The Object Rule.** Mono labels sit on or inside the object they describe (a pad's printed part number, a table header, a terminal bar). They never float above a heading as a kicker.

## Layout

The page is a single column of sections capped at 1240px (spacing.max), with gutters of clamp(16px, 4vw, 56px). Section tops are clamp(64px, 9vw, 128px) apart, and a section head (max 760px) sits 44px above its content.

The hero is an asymmetric two-column grid at 11fr : 13fr. Copy goes on the left and the pad stage takes the larger right side. Other two-column bands use 6fr : 5fr (copy and screenshot) or a 1fr + 220px rail (the table plus vertical USB-ID strip).

Three-up strips use equal columns with 28px inner padding, divided by hairline left borders rather than gaps or cards.

Two breakpoints. At 960px every multi-column grid collapses to one column, and vertical dividers become top hairlines. At 720px nav links hide, leaving the brand and Download. Tables reflow into two-line rows, and wide ASCII schematics and timelines swap to pre-drawn narrow versions.

## Elevation & Depth

Chrome is flat and separated by tone and hairlines. Real depth belongs only to physical things: the pad, drawn in 3D perspective (rotateX 28deg, rotateZ -6deg) with a large soft drop shadow, and the app screenshot. The primary button carries a small tactile lift. The sticky nav is frosted glass (78% slate with saturate 140% and blur 14px). Glow appears only as emitted light: bloom and spill blurs on the pad edge, and a `drop-shadow(0 0 6px currentColor)` on lit strokes.

### Shadow Vocabulary
- **Button lift** (`box-shadow: 0 1px 0 rgb(255 255 255 / 0.5) inset, 0 8px 20px -10px rgb(0 0 0 / 0.6)`): primary buttons at rest. On hover it deepens to `0 12px 28px -10px rgb(0 0 0 / 0.7)` with a 1px rise.
- **Object drop** (`filter: drop-shadow(0 40px 50px rgb(0 0 0 / 0.55))`): the rendered pad.
- **Screenshot drop** (`filter: drop-shadow(0 30px 60px rgb(0 0 0 / .45))`): product screenshots.
- **Emitted glow** (`filter: drop-shadow(0 0 6px currentColor)`): lit edge strokes in diagrams.

### Named Rules
**The Only Objects Cast Shadows Rule.** Panels, consoles, terminals and table rows sit flat with a hairline outline. Shadows are for the pad, the device screenshot and the primary button's tactile edge.

## Shapes

There are three radii. 6px (rounded.sm) for small square controls: copy buttons and priority keys. 14px (rounded.md) for containers: console and terminal. A full pill (rounded.pill) for buttons, chips and status tags. The pad itself uses its own physical radii (38px outer, 24px mat). Borders are 1px, drawn as hairlines, or as inset box-shadows on ghost buttons. Legend rows use a dashed hairline, echoing the pad's stitched inner seam. Signal markers are 8px circles.

**The Drawn In Characters Rule.** Framing strips are typed in box-drawing characters (`┌──┐`, `└──┘`, `── LABEL ───`) in a dim slate. They are decorative and `aria-hidden`; the content they frame is real markup.

## Components

### Buttons
Solid, rounded and quietly tactile.
- **Shape:** full pill (999px), minimum height 46px.
- **Primary:** Frost Text fill with Slate Ground text, 600 weight, 16px, 22px side padding, button-lift shadow.
- **Hover / Focus:** rises 1px with a deeper shadow over 0.2s on the spring ease. Pressing returns it to place at scale 0.98. Focus uses the global 2px Emitted Cyan outline at a 3px offset.
- **Ghost:** transparent, with an inset 1px Hairline Strong ring that turns Fog Muted on hover.
- **Small:** 36px high, 16px padding, 14px text; used for nav Download.

### Chips (signal selector)
- **Style:** transparent, 1px Hairline Strong border, pill, Geist 500 13px in Fog Muted, led by an 8px dot in the signal's own colour.
- **State:** hover lifts the text to Frost and the border to Fog Muted. Pressed (`aria-pressed="true"`) fills with Slate Pressed. Transitions run 0.15s.

### Status Tags
- **Style:** Mono 500 12px pill with a Hairline Strong border, in Fog Muted. The Verified variant turns Verified Green with a translucent green border. Wording stays honest: "Verified" or "Untested".

### Terminal Pane
- **Corner Style:** 14px.
- **Background:** Slate Well, 1px Hairline Strong outline, no shadow.
- **Bar:** 12px Steel Label title on the left and a mono Copy button on the right, divided by a hairline.
- **Body:** Mono 13.5px/1.7 in Fog Muted. The `$` prompt is Emitted Cyan and comments are Steel Label.

### Signal Console
The pad's control surface: a 14px container in translucent Slate Raised holding a chip row and a mono readout. The readout has a 64px key column in Steel Label, a block-glyph waveform in Emitted Cyan, and the HID packet hex in Fog Muted with ellipsis.

### Spec Strip
Hairline-divided columns or rows instead of cards. Columns have 28px inner padding with left hairlines. The definition-list variant has a Label term above a Figure value, in 2 columns.

### Navigation
Sticky, frosted slate bar with a hairline bottom. The wordmark is Geist 650 at 18px next to the lit-edge mark. Links are 14px Fog Muted and turn Frost on hover, with no underline. Below 720px, links hide and the small Download button stays.

### Waveform Legend (signature)
Mono rows of pattern name, an animated block-glyph waveform (`▁▂▃▄▅▆▇█`) in Emitted Cyan at 18px, and its meaning in Fog Muted, separated by dashed hairlines. The waveforms are generated from the same timing functions that drive the pad.

### Rendered Pad (signature)
An SVG mousepad in perspective. It has a weave pattern, grain, a stitched dashed inner seam, a printed mono part label, and edge strokes with bloom and spill blurs that carry the live signal. It leans slightly closer on interaction over 0.9s on the spring ease.

## Do's and Don'ts

### Do:
- **Do** keep every saturated hue as emitted light or a signal marker: pad edges, waveforms, prompts, 8px dots, the Verified tag.
- **Do** set bytes, IDs, commands, waveforms and part labels in Geist Mono with slashed zero.
- **Do** separate content with hairlines (rgb(150 172 198 / 0.11)) and typed box-drawing rules, not cards.
- **Do** use the one spring ease (cubic-bezier(.2,.9,.3,1)) for movement and stop all looping motion under `prefers-reduced-motion`, rendering a still frame instead.
- **Do** keep prose in Fog Muted and labels in Steel Label; both clear AA on the slate ground.
- **Do** provide narrow-screen versions of wide ASCII drawings rather than letting them scroll as the only option.

### Don't:
- **Don't** fill buttons, panels or headings with cyan or any signal hue; the primary button is frost on slate.
- **Don't** place mono labels or eyebrows above headings; labels live on the object they describe.
- **Don't** wrap features in shadowed cards; depth is for the pad and the device shot only.
- **Don't** introduce a light theme for this world; it is a dark bench by definition (`color-scheme: dark`).
- **Don't** use colour alone to carry meaning; every signal is also named and has a pattern.
