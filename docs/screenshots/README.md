# Screenshot provenance

All profiles and device addresses shown are synthetic. The screenshots use UI
code from the development checkouts.

- `luci-profiles.jpg` and `luci-profile-detail.jpg`: captured on 2026-12-08 from
  LuCI in a disposable OpenWrt 25.12.5 Docker container with development sources
  overlaid. Family has two synthetic devices, 120- and 180-minute daily
  allowances, and scheduled overnight down time. Guests has one synthetic
  device and separate allowances. The list screenshot is cropped to Profiles.
- `mobile-*-light.png`: copied from the sibling mobile repository's
  `docs/screenshots/` after rendering its production widgets with existing test
  fixtures. These are widget captures, not physical-device screenshots or app
  store assets. The profile preview is read-only.

To refresh LuCI, follow [the Docker UI workflow](../../docker/README.md), overlay
the current sources, and populate only invented profiles and locally
administered MAC addresses (`02:00:00:00:00:01` etc.) in a disposable container.
Capture the Profiles list and the Family profile editor after verifying the rendered values.
Never use a live household router for public screenshots.
