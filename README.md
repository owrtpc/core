# ProfileTime for OpenWrt

The release packages are `profiletime` and `luci-app-profiletime`.
Use the [one-time package migration](docs/INSTALL.md#one-time-migration-from-the-split-owrtpc-packages)
when upgrading from OWRTPC. ProfileTime retains the existing UCI configuration,
stored usage, LuCI route and ubus interfaces.

ProfileTime is an independent, open-source parental control tool for OpenWrt
25.12 and newer. Its standalone backend uses UCI, rpcd and nftables/firewall4; an optional
LuCI package supplies the web interface. The backend and LuCI package are
free of charge and open source.

The backend and LuCI packages are architecture-independent and designed for
routers running OpenWrt 25.12 or later. Compatibility with earlier versions is
not guaranteed. See the [installation guide](docs/INSTALL.md) for dependencies
and setup details.

The project is maintained under the [owrtpc GitHub organization](https://github.com/owrtpc).
The canonical repository is
[owrtpc/core](https://github.com/owrtpc/core).

## Features

ProfileTime is compatible with Adblock for OpenWrt and AdGuard Home. DNS filters
continue to filter domains, while ProfileTime adds per-profile internet time
limits and scheduled pauses on the router. You can also use it alongside
parental controls on individual devices.

### Profiles, connected devices, and quick controls

- **Independent profiles.** Give family members or guests their own rules and
  group their phones, computers, or consoles under one profile. Each device
  belongs to at most one profile.
- **Usage at a glance.** See devices, daily time used and remaining, scheduled
  down time, and current access state in the LuCI profile list.
- **Quick actions.** Block or unblock access immediately, grant one or four hours
  of extra time, or allow the rest of the day. Extra time preserves any unused
  base allowance and does not override scheduled down time.

![LuCI profile list showing Oliver, Emily, and Guests, assigned devices, time remaining, and quick actions](docs/screenshots/luci-profiles.jpg)

### Daily allowances and scheduled down time

- **One budget per profile.** Set separate daily limits for Monday–Thursday
  and Friday–Sunday. Two devices active for 30 minutes consume 60 minutes
  from their shared budget.
- **Scheduled pauses.** Set separate down-time windows for Sunday–Thursday
  and Friday–Saturday, including windows that cross midnight.

![LuCI Oliver profile editor showing two assigned devices, daily allowances, and overnight windows](docs/screenshots/luci-profile-detail.jpg)

LuCI reports quick-action results through native notifications. You can also
reset ProfileTime data after confirmation without reinstalling its packages.
Usage is periodically checkpointed to flash at a configurable interval.

### Companion app for Android and iOS

- **Manage profiles from your phone.** View access state, device usage, and
  profile schedules in the [ProfileTime companion app](https://profiletime.oddanvil.studio/).
  Connect over your home network or through a separately configured VPN. The app is in
  preparation for launch, with Italian, English, French, German, and Spanish
  planned.

<p>
  <img src="docs/screenshots/mobile-profiles-light.png" width="240" alt="ProfileTime mobile app showing the profile list, access status, and time remaining">
  <img src="docs/screenshots/mobile-details-light.png" width="240" alt="ProfileTime mobile app showing a profile’s devices, usage, and schedule">
</p>

The LuCI screenshots come from the OpenWrt Docker demo. The mobile screenshots
come from app test fixtures. All examples use synthetic data.
See [screenshot provenance](docs/screenshots/README.md).

## Daily allowance semantics

Allowances are stored in minutes per profile, separately for Monday–Thursday
and Friday–Sunday. Usage is measured in
**device-minutes**. If two devices assigned to the same profile are active for
30 minutes at the same time, that profile consumes 60 minutes. Usage belonging
to another profile is accounted independently.

A device is considered active during a sampling interval when it transfers at
least `activity_threshold_bytes` bytes. The default is 128 KiB per sample, so
small keepalives and standby telemetry do not consume the allowance. For
profiles with a finite allowance, a first meaningful burst creates a candidate
session and a second burst within five minutes confirms it, provided the
candidate has not already expired after three minutes of quiet samples. Short
buffering gaps are counted only if traffic resumes within three minutes;
otherwise the silent tail is discarded. Unlimited profiles skip session
calculations entirely.
Each profile can still override the threshold as an advanced fallback. This
remains a network-traffic heuristic: the router cannot know the physical power
or screen state of a generic client.

owrtpcctl diagnostics shows the time attributed to every configured device,
its current activity state and the most recent sampled byte count. These
per-device counters are diagnostic only: enforcement continues to use the
cumulative profile total. They are checkpointed with profile usage and reset at
the local day boundary. After upgrading from an older release, usage already
accumulated earlier that day remains unattributed until the next daily reset.

The router's local calendar selects the allowance period. Usage still resets
at each local calendar-day boundary, so each day receives the allowance
configured for its period. Bedtime is selected independently by the evening
when it starts: Sunday–Thursday use the earlier group and Friday–Saturday the
later group. An overnight window continues with that same group after midnight.

## Repository layout

`profiletime/` contains the standalone router backend package (`Makefile`, `files/`).
`luci-app-profiletime/` contains the optional LuCI package (`Makefile`, `htdocs/`,
`root/`, `po/`). Tests, documentation and build tools are shared in this repository.
The sibling `owrtpc/mobile` repository contains the Docker-first Flutter app;
there is no separate LuCI repository.

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the design and
[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) for build and test instructions.
The [Docker environment](docker/README.md) runs the real OpenWrt 25.12.5 ARM64
userspace extracted from a sysupgrade image for UI, API and backend smoke tests.

## Installation

Install `profiletime` first, then optionally `luci-app-profiletime`. The interface depends
on the backend; the backend runs without LuCI. Follow [installation and manual
LuCI upload instructions](docs/INSTALL.md). Existing monolithic installations
require the documented backup/checkpoint migration before uploading r22 or newer.
See [development instructions](docs/DEVELOPMENT.md) for SDK builds, and the
[shared API contract](docs/API.md) for client dependencies and permissions.

## Project status

This is an early MVP. Test it on a non-critical router before relying on it.
MAC-address based identity is appropriate for a home-network control, but a
client that can change or spoof its MAC address can bypass it.

Firewall software/hardware flow offloading must currently be disabled so every
forwarded packet reaches the accounting hook. See the architecture notes for
details.

## Mobile app

The [Android and iOS companion app](https://profiletime.oddanvil.studio) has
implemented M3 functionality. Its separate repository includes
English/Italian localization, HTTPS certificate pairing, remembered credentials,
live profiles, quick actions and transactional profile creation, editing and
deletion and ordering. Follow the [connection guide](docs/MOBILE_SETUP.md) for
router HTTPS setup and pairing, and the [external VPN guide](docs/MOBILE_VPN.md)
for access outside home. Remaining physical-device release checks and public
app distribution are tracked in the roadmap.
See [the public release roadmap](docs/ROADMAP.md) for tracked work and
[the mobile design](docs/MOBILE_APP.md) for the V1 scope, security boundary,
interaction model and delivery roadmap.

## Contributing and security

Bug reports and focused pull requests are welcome. Read
[CONTRIBUTING.md](CONTRIBUTING.md) before submitting a change. Please report
security issues according to [SECURITY.md](SECURITY.md), not in a public issue.

## License

ProfileTime Core, including the backend and LuCI interface, is licensed under
the [GNU General Public License, version 3](LICENSE), or (at your option) any
later version. Earlier releases distributed under Apache-2.0 retain that license.

OpenWrt and LuCI are separate projects. ProfileTime is not affiliated with or
endorsed by the OpenWrt project.

OpenWrt is a registered trademark owned by Software Freedom Conservancy (SFC).
See [OpenWrt](https://openwrt.org) and its [trademark policy](https://openwrt.org/trademark).
ProfileTime is the product name. “For **OpenWrt**” describes router compatibility.

See the [ProfileTime website](https://profiletime.oddanvil.studio).
For Android/iOS guides, privacy, screenshots and issues, use
[public mobile support](https://github.com/owrtpc/mobile-support).
The mobile app requires the router core; the core works without the app.
