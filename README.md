<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/img/wordmark.svg">
    <img src="docs/img/wordmark-light.svg" alt="Lyskant" height="64">
  </picture>
</p>

# Lyskant

**Your mousepad, lit with what matters.**
Lyskant is a tiny native Mac menu bar app that controls RGB mousepads directly over USB, with no vendor software,
and turns the light around your desk into quiet signals: Claude finished, Codex needs you, Slack is waiting, you're on air.

<p>
  <a href="https://github.com/khvedela/lyskant/releases/latest">Download for Mac</a> ·
  <a href="https://khvedela.github.io/lyskant/">Website</a> ·
  <a href="#supported-pads">Supported pads</a> ·
  <a href="#the-light-language">The light language</a>
</p>

- **Native and tiny.** About 600 KB. Uses no CPU while your pad shows a steady colour, and about 25 MB of memory.
- **No vendor software.** Talks to your pad's own lighting protocol through macOS. No drivers, no account, no internet.
- **A light language.** Colour says *who*, the pattern says *what*: a pulse means done, breathing means it's waiting on you, a flash means an error, a fill means time.
- **Free.** Everything described here is free. Paid extras may come later.

## Install

1. Download **[Lyskant.dmg](https://github.com/khvedela/lyskant/releases/latest/download/Lyskant.dmg)**, open it and drag **Lyskant** onto **Applications**.
2. Open Lyskant. Releases aren't notarized by Apple yet, so the first time macOS says it can't verify the app: open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. You only do this once.
3. Optional: download `lyskant` from the same release and move it onto your path, for example `~/.local/bin/`.

Requires macOS 26 or later on Apple silicon.

## The light language

Every signal is one of three kinds:

| Kind | What it is | Example |
|---|---|---|
| **Ambient** | Your own colour and effect | Purple, breathing |
| **Glance** | A quiet, ongoing state on part of the pad | Slack has 3 unread: the right edge glows violet |
| **Interrupt** | A short whole-pad event, then it fades | Claude finished: three green pulses |

Higher priority wins (an error beats On Air, which beats "needs you", then meetings, then "done", then chat), and
everything fades back to your colour over 600 ms.

## Integrations

| Source | What the pad does |
|---|---|
| **Claude Code** | Shimmers coral while working, green when done, amber when it needs you, red on error |
| **Codex** | Teal pulse when a turn ends. If Claude is busy too, each takes half the pad |
| **ChatGPT** | Soft pulse on new replies, only while it's in the background |
| **Slack, Teams, Messages, Mail, Discord, WhatsApp, Telegram** | The edge glows in the app's colour, brighter with more unread. Teams stays quiet during calls |
| **Any other app** | Any Dock badge, in a colour taken from the app's icon |
| **On Air** | Red while your camera or mic is live; one edge keeps your colour. Chat waits and replays after the call |
| **Meetings** | Fills white over the last five minutes before a calendar call |
| **Focus timer** | Drains across the pad; messages wait until the break |
| **Low battery, lock/unlock** | Dark when locked, then a quick roll-call of what's waiting when you're back |
| **Anything else** | `lyskant://` links, the `lyskant` CLI and a local API for scripts, CI, Raycast and Shortcuts |

Connect your AI agents in one line each:

```bash
lyskant setup claude
lyskant setup codex
```

Both keep your existing hooks and notify commands.

## Supported pads

| Brand | Models | Status |
|---|---|---|
| SteelSeries | QcK Prism Cloth | ✅ Verified |
| SteelSeries | QcK Prism Cloth Medium, 3XL, 4XL, 5XL, Destiny and CS:GO editions | Untested |
| Razer | Firefly, Firefly V2, Firefly V2 Pro, Firefly Hyperflux, Goliathus Chroma (regular, Extended, 3XL), Strider Chroma | Untested |
| Corsair | MM700 RGB, MM700 RGB 3XL, MM800 RGB Polaris | Untested |
| HyperX | Fury Ultra, Pulsefire Mat, Pulsefire Mat RGB XL | Untested |
| ASUS ROG | Balteus, Balteus Qi | Untested |
| Cooler Master | MP750 (M, L, XL) | Untested |
| Roccat | Sense AIMO (Mid, XXL) | Untested |
| AOC | AGON AMM700 | Untested |
| Holtek-based | Generic A1FA RGB mousemats | Untested |

**Untested** means the protocol is implemented but nobody has confirmed it on real hardware yet.
Own one? [Tell us if it works](../../issues/new?template=device-report.yml). That's the fastest way a model becomes Verified.

## CLI

```bash
lyskant ff0080 00ffcc            # one colour per half
lyskant breathing                # effects: solid, breathing, rainbow, wave
lyskant signal deploy green pulse
lyskant timer 25                 # focus timer
lyskant devices                  # connected and supported pads
```

## Local API

Lyskant listens on `127.0.0.1:47811`. Every request needs the header `X-Lyskant: 1` (this stops web pages from reaching it).

```bash
curl -H 'X-Lyskant: 1' -d 'name=ci&color=red&pattern=flash' localhost:47811/signal
curl -H 'X-Lyskant: 1' -d 'name=ci' localhost:47811/clear
curl -H 'X-Lyskant: 1' localhost:47811/state
```

Commands: `signal`, `clear`, `color`, `effect`, `power`, `brightness`, `timer`, `state`, `show`.
The same commands work as links: `open "lyskant://signal?name=ci&color=red&pattern=flash"`.

## Build from source

```bash
./build.sh            # build and install
./build.sh --package  # build dist/Lyskant.dmg
```

## Privacy

Lyskant makes no network requests to the internet and collects nothing. Accessibility access is used only to read unread
badges on Dock icons. Calendar access reads only the next five minutes of events. See [SECURITY.md](SECURITY.md).

## License

Lyskant is **source-available** under the [Functional Source License 1.1 (FSL-1.1-ALv2)](LICENSE.md):

- You may use, read, modify and share it for free, including at work.
- You may **not** offer it, or a modified version, as a competing commercial product or service.
- Each release automatically becomes **Apache-2.0** open source two years after it is published.

The name, logo and icon are trademarks and are not covered by the license; forks must rebrand. See [TRADEMARKS.md](TRADEMARKS.md).
Device protocol credits and other notices are in [NOTICE.md](NOTICE.md). Contributions require the [CLA](CLA.md).

© 2026 David Khvedelidze
