# Contributing to Lyskant

Thanks for helping. The most valuable contribution right now is **testing a pad**: almost every supported model is marked
*Untested* until someone confirms it.

## Report whether your pad works

1. Install Lyskant and run `lyskant devices`.
2. Open a [device report](../../issues/new?template=device-report.yml) with the output, your pad's name and what happened.

A confirmed report moves the model from *Untested* to *Verified*.

## Add support for a new pad

Drivers live in `Sources/Core/Drivers/`. A driver is a `DeviceSpec` (brand, model, USB IDs, zone count, layout) plus a
`BaseDriver` subclass that turns one colour per zone into HID reports. Copy an existing driver that is closest to yours.
Write the code yourself from protocol documentation or your own USB captures; don't paste code from other projects.

## Build

Requires macOS 26 or later and the Xcode 26 command line tools.

```bash
./build.sh            # build and install to ~/Applications and ~/.local/bin
./build.sh --package  # build dist/Lyskant.dmg without installing
```

## Pull requests

- Keep each pull request to one change, and describe how you tested it.
- Match the existing style: small files, plain names, comments that say why.
- **Contributor License Agreement:** before your first pull request is merged you'll be asked to accept the
  [CLA](CLA.md). It lets the project keep a free version and also offer paid features later. You keep the copyright to your work.

By participating you agree to follow the [Code of Conduct](CODE_OF_CONDUCT.md).
