# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Stack

delegated: plain static HTML, CSS and a little vanilla JS in `docs/`, served by GitHub Pages. Chosen because the site is one page, needs no build step, and must stay alive with zero maintenance.

(The product itself is a native macOS app in Swift/SwiftUI; this record covers the marketing site.)

## Users

Two audiences, weighted equally:

- **AI-heavy developers** on a Mac running Claude Code, Codex and similar agents. They hand work to an agent, switch to something else, and need to know the moment it finishes, needs approval or fails, without watching the terminal.
- **Desk-setup enthusiasts** who own an RGB mousepad and use a Mac. Vendor software is Windows-only or heavy (SteelSeries GG is an .exe); they want their pad's lighting to just work on macOS.

## Product Purpose

Lyskant is a tiny native menu bar app that controls RGB mousepads directly over USB, with no vendor software, and turns the pad's edge light into a quiet signal channel for what's happening on the Mac. Success: the visitor downloads it, their pad lights up, and they connect at least one signal source.

## Positioning

The pad on your desk becomes an ambient status light with a grammar of its own (the "light language": colour says who, the pattern says what). Mood-lighting apps don't do this, and neither do notification apps, because they don't own a light in your peripheral vision. Vendor apps can't either: they are single-brand and Windows-first. Lyskant drives pads from many brands and speaks for many apps at once.

## Operating Context

- A Mac on a desk with an RGB mousepad plugged in by USB. The pad sits in peripheral vision all day.
- Agents run in a terminal or the Claude/Codex apps; chat apps (Slack, Teams, Messages…) sit in the Dock with unread badges; calls happen on camera.
- Setup: download the DMG from GitHub Releases and drag the app to Applications (unsigned until notarization: System Settings → Privacy & Security → Open Anyway), optionally run `lyskant setup claude` / `lyskant setup codex`.

## Capabilities and Constraints

- macOS 26+ on Apple silicon. Menu bar only (no Dock icon). ~600 KB app, 0% CPU at rest, ~25 MB memory.
- Light language: **Ambient** (your colour/effect), **Glance** (quiet persistent state on part of the pad), **Interrupt** (short whole-pad event). Patterns: pulse = done, breathe = waiting on you, flash = error, fill = time, think = working.
- Integrations: Claude Code, Codex, ChatGPT, Slack, Microsoft Teams, Messages, Mail, Discord, WhatsApp, Telegram, any Dock badge (colour from app icon), On Air (camera/mic), Meetings (calendar, last 5 minutes), Focus timer, low battery, lock/unlock, `lyskant://` links, `lyskant` CLI, local HTTP API on 127.0.0.1:47811.
- Devices: 33 models across SteelSeries, Razer, Corsair, HyperX, ASUS ROG, Cooler Master, Roccat, AOC, Holtek-based. **Only SteelSeries QcK Prism Cloth is verified on hardware; every other model is "Untested"** and must be labelled that way.
- Effects: Solid, Breathe, Rainbow, Wave; brightness, speed, per-edge colour.
- Undecided: paid features (none defined yet), notarization (needs an Apple Developer ID), domain (lyskant.com is unregistered; the site currently lives at the GitHub Pages URL).

## Brand Commitments

- Name: **Lyskant** (Nordic-rooted: "light edge"). Trademark of David Khvedelidze; see TRADEMARKS.md.
- License: source-available, FSL-1.1-ALv2 (free to use; no competing commercial use; each release becomes Apache-2.0 after two years).
- Voice: plain, precise, a little warm; says what the light does in concrete terms. Honest about what's untested or unsigned.
- Not affiliated with any pad maker or integrated app; third-party names are used only to say what Lyskant works with.

## Evidence on Hand

- Real screenshots of the app panel (main, Signals, Pads) captured during development; the app can be re-captured at any time.
- Real hardware: a SteelSeries QcK Prism Cloth driven by Lyskant.
- No testimonials, users, download counts, press or benchmarks yet. Do not invent any.

## Product Principles

1. The light should mean something: every colour and pattern answers "who" and "what".
2. Quiet by default: glances stay at the edge of attention; only interrupts take the whole pad, briefly.
3. Native and featherweight: no background cost, no accounts, no internet.
4. Honest support: say what is verified, what is untested, and what macOS will ask for.
5. Free first: everything shipped today is free; paid extras may come later (terms undecided).

## Accessibility & Inclusion

Colour is never the only carrier of meaning: patterns (pulse, breathe, flash, fill) distinguish signals for colour-blind users, and the panel names every active signal in text. The site must meet WCAG 2.1 AA contrast and honour reduced motion.
