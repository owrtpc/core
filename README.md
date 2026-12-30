# ProfileTime for OpenWrt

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

## Before enabling limits

ProfileTime helps adults supervise internet access. It cannot guarantee that a
device stays blocked. Mobile data, other networks and a changed MAC address
can bypass the rules. Traffic estimates can be inaccurate and a power cut can
lose recent counts. A configuration error or fault can also interrupt access.

Manage only networks and devices you are authorized to control. Keep essential
devices outside restricted profiles, test one device first and retain an
independent way to administer the router. See the [recovery steps](docs/INSTALL.md#safe-setup-and-recovery)
and [licence sections 15–17](LICENSE#L589-L620) on warranty and liability.
Mandatory rights under applicable law remain unaffected.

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
Live usage is kept in RAM. ProfileTime saves it to flash when the service stops
cleanly. A sudden loss of power can lose usage recorded since the last save.

### Companion app for Android and iOS

- **Manage profiles from your phone.** View access state, device usage, and
  profile schedules in the [ProfileTime companion app](https://profiletime.oddanvil.studio/).
  Connect over your home network or through a separately configured VPN.
  [Download ProfileTime on the App Store](https://apps.apple.com/app/id6845451185)
  for iPhone and iPad. Android is coming to Google Play.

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

profiletimectl diagnostics shows the time attributed to every configured device,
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

In LuCI, open **System > Software**, update the package list and search for
`profiletime`. If it does not appear, download the
[signed APKs](https://github.com/owrtpc/core/releases/latest).

Install `profiletime` first, then optionally `luci-app-profiletime` for the
web interface. See the [installation guide](docs/INSTALL.md) for LuCI, SSH and
updates.
See [development instructions](docs/DEVELOPMENT.md) for SDK builds.

## Use ProfileTime over SSH

After installing the core, open an SSH session on the router as an administrator.
Use the CLI for local diagnostics and `ubus` to read or change profiles.

```sh
profiletimectl status
profiletimectl diagnostics
ubus call profiletime status
```

To create a profile, get the current configuration revision and include it in
the request. This example sets daily limits of 60 minutes Monday–Thursday and
90 minutes Friday–Sunday, with no bedtime windows. The empty `devices` array
creates a profile without devices. To assign a test device, put its unassigned
MAC address in the array as a JSON string.

```sh
revision=$(ubus call profiletime edit_snapshot | jsonfilter -e '@.revision')
ubus call profiletime profile_create "$(cat <<EOF
{
  "expected_revision": "$revision",
  "name": "Oliver",
  "enabled": true,
  "mon_thu_daily_minutes": 60,
  "fri_sun_daily_minutes": 90,
  "sun_thu_bedtime_start": "",
  "sun_thu_bedtime_end": "",
  "fri_sat_bedtime_start": "",
  "fri_sat_bedtime_end": "",
  "activity_threshold_bytes": 0,
  "devices": []
}
EOF
)"
```

Check for `"success": true` and copy the returned `section` ID. If you get
`conflicting_edit`, read a fresh snapshot and review it before trying again.
If the connection drops during creation, check the profile list before retrying.

To pause or resume a profile, replace `SECTION_ID` with that ID. A pause blocks
internet access for devices assigned to the profile. Resuming clears the manual
pause, with time limits and scheduled pauses still in effect.

```sh
ubus call profiletime set_block '{"profile":"SECTION_ID","blocked":true}'
ubus call profiletime set_block '{"profile":"SECTION_ID","blocked":false}'
ubus call profiletime status
```

See the [router API reference](docs/API.md) for methods, payloads and permissions.

## Project status

This is an early MVP. Test it on a non-critical router before relying on it.
ProfileTime applies rules to the MAC address assigned to each device. A device
that switches to a different address needs to be assigned again. A fixed private
Wi-Fi address for the home network works as long as it stays the same.

Firewall software/hardware flow offloading must currently be disabled so every
forwarded packet reaches the accounting hook. See the architecture notes for
details.

## Mobile app

[Download ProfileTime on the App Store](https://apps.apple.com/app/id6845451185)
for iPhone and iPad. The Android version is coming to Google Play.

The [Android and iOS companion app](https://profiletime.oddanvil.studio) has
implemented M3 functionality, including HTTPS certificate pairing, remembered
credentials, live profiles, quick actions and transactional profile creation,
editing, deletion and ordering.

For Core 0.5.6 through 0.5.8, update the iOS app to 0.6.6 or later. If an older app cannot
connect, use the matching LuCI package to manage the router.

**Languages in the iOS app**

- English
- Italian (Italiano)
- French (Français)
- German (Deutsch)
- Spanish (Español)
- Simplified Chinese (简体中文)

The **App Store listing** uses the same six languages, with English (U.S.) and
Spanish (Spain) as its regional locales.

Follow the [connection guide](docs/MOBILE_SETUP.md) for router HTTPS setup and
pairing, and the [external VPN guide](docs/MOBILE_VPN.md) for access outside home.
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
