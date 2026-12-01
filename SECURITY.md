# Security

Lyskant talks to USB devices, reads Dock badges through Accessibility, and runs a small HTTP server on `127.0.0.1:47811`.
Please report anything that could let another app, a web page or another user abuse those abilities.

## Reporting

Use **Security → Report a vulnerability** on this repository to send a private report. Please don't open a public issue.
You'll get a reply within 7 days. Fixes for confirmed issues ship in the next release, with credit if you want it.

## Design notes

- The local API listens on the loopback address only, and every request must carry the header `X-Lyskant: 1`.
  Browsers can't add that header to a cross-site request without a CORS preflight, which Lyskant never answers, so web pages can't reach it.
- Accessibility access is used only to read the `AXStatusLabel` (unread badge) of Dock items.
- Calendar access reads event start times, titles, attendees and links in the next five minutes. Nothing leaves your Mac.
- Lyskant makes no network requests to the internet.
