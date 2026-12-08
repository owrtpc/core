# Screenshot provenance

All profiles and device addresses shown are synthetic. The screenshots use UI
code from the development checkouts.

- `luci-profiles.jpg` and `luci-profile-detail.jpg`: captured in English from
  LuCI in a disposable OpenWrt 25.12.5 Docker container with development sources
  overlaid. Oliver, Emily, and Guests are fictional. The demo displays device
  aliases such as “Oliver’s tablet” in place of technical identifiers.
- `mobile-*-light.png`: rendered in English from the Flutter app's production
  widgets in its Docker test environment. The capture uses fictional profiles
  and locally administered device addresses. The preview is read-only.

To refresh LuCI, follow [the Docker UI workflow](../../docker/README.md), overlay
the current sources, and populate only invented profiles and locally
administered MAC addresses (`02:00:00:00:00:01` etc.) in a disposable container.
Capture the Profiles list and the Oliver profile editor after verifying the rendered values.
Never use a live household router for public screenshots.
