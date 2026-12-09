# Core licensing and release metadata

From 0.5.2, ProfileTime Core and the optional LuCI interface are distributed
under GPL-3.0-or-later. The complete licence is installed at
`/usr/share/licenses/profiletime/LICENSE` and, with LuCI,
`/usr/share/licenses/luci-app-profiletime/LICENSE`. The public source for each
release is the matching Git tag; package `.buildinfo` records the exact commit.
Runtime behavior in 0.5.2 is unchanged from 0.5.1; package version, licence
metadata and notices are regenerated and signed rather than relabelling an old
APK or overwriting its provenance.

GPL permits commercial use and distribution, subject to its conditions. When
conveying a covered binary, provide its corresponding source and licence rights
as required by the GPL. It does not impose a fee payable to this project or
require publication of modifications used only internally.

Earlier Apache-2.0 distributions retain their existing grants. Removing an old
GitHub release page does not revoke those grants, delete Git tags/history or
prevent the use of earlier copies. Current release presentation and historical
licensing are distinct. See [LICENSE](../LICENSE) and [NOTICE](../NOTICE).

The mobile app is a separate project communicating over authenticated HTTPS.
Its source, dependencies, licence review and store publication are managed
separately. This core licence change does not change the app's licence.
