# Lyskant identity

**Concept:** a dark object whose only colour is the light at its edge — "lys" + "kant" — where the lit run (left side, corner, bottom) quietly draws an L.

- **Grid:** mark on 64×64; rounded square with stroke centreline 9→55, corner radius 14, stroke 6, butt caps. The lit segment runs (9,29)→(35,55); two 6-unit gaps separate it from the unlit edge.
- **Scaling:** every size keeps the same ratios — radius = 0.304 × side, stroke = 0.13 × side (menu bar: side 12.5, r 3.75, stroke 1.5; app icon: side 440, r 134, stroke 44 inside the 824 body at 100,100, r 185).
- **Wordmark:** hand-drawn monoline geometric letters as paths/strokes (no fonts), weight 6 = the mark's stroke; cap top 12, x-height 24, baseline 52, 16-unit gap after the mark.
- **Colours:** slate ground `#0d1117`, frost `#e6ecf2`, light `#5ee6ff`. Cyan is used only for the lit edge and its glow — nothing else is ever cyan.
- **Menu bar:** `menubar.svg` is a template image; the unlit edge is 40% alpha black, the lit edge solid. On light backgrounds, swap frost for slate in `mark.svg`.
- **Glow:** only in the app icon and social card (blur of the lit path itself); the flat mark and wordmark never glow.
- **Do:** keep the lit edge bottom-left; keep clear space of one stroke radius (14 units) around the mark; let the light change colour in-product to mean "who".
- **Don't:** light the whole outline, add rainbow/RGB gradients, rotate or mirror the mark, close the gaps, or set the name in a different weight next to the mark.
