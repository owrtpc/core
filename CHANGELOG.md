# Changelog

All notable changes to this project will be documented in this file. The format
is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the
project intends to follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.5.8] - 2026-12-30

### Fixed

- Bound each IPv4 and IPv6 neighbour lookup to two seconds so a stalled
  query cannot prevent discovery from returning DHCP and profile data.

## [0.5.7] - 2026-12-17

### Fixed

- Let OpenWrt stop ProfileTime once during package removal. A redundant
  deactivation could interrupt removal of the ProfileTime firewall include.

### Changed

- Explain device identity limits and safe setup before applying rules in LuCI.
  Document recovery, supported iOS access and urgent security reporting.

## [0.5.6] - 2026-12-13

### Fixed

- Stop enforcing policies immediately when the service stops or the core is
  removed. Firewall reloads cannot restore the policy of a stopped service.
- Remove the ProfileTime firewall include on uninstall and retain it across
  upgrades.

## [0.5.5] - 2026-12-12

### Changed

- Use `profiletime` for the router service, UCI configuration, ubus API and
  firewall integration. The command-line tool is `profiletimectl`. The updated
  mobile app and LuCI package use the renamed API.
- Keep live usage in RAM and save it at an orderly service stop. A sudden loss
  of power can lose usage recorded since the last save.
- Scope the standalone API grant to ProfileTime. LuCI owns its additional
  configuration permissions.

## [0.5.4] - 2026-12-12

### Fixed

- Preserve the administrator's choice to keep the service disabled during
  package upgrades while allowing an explicit manual start.

### Changed

- Remove historical package conflicts, install-time config migrations, and the
  legacy RPC permission alias. LuCI uses the canonical core permission.

## [0.5.3] - 2026-12-11

### Changed

- Discover devices through the ProfileTime core on stock OpenWrt, even without
  the LuCI RPC module. Prefer configured names to DHCP client names and keep
  the MAC visible in the device list.

## [0.5.2] - 2026-12-09

### Changed

- Distribute the backend and LuCI interface under GPL-3.0-or-later, with the
  complete licence included in both APKs and updated SPDX/package metadata.
  Earlier Apache-2.0 distributions retain their existing rights.
- Integrate the public documentation/licensing branches and link public mobile
  support. Runtime behavior is unchanged from 0.5.1.


## [0.5.1] - 2026-12-09

### Fixed

- Allow the scoped `uci.get` HTTP RPC method needed by dedicated ProfileTime
  accounts. Preserve the existing configuration read allowlist and separation
  between read-only and write-capable access. Administrator access is unchanged.
- Verify that anonymous, invalid, expired and unprivileged sessions cannot read
  ProfileTime data or invoke controls. Restricted accounts cannot read login
  configuration or change general network/firewall configuration.

### Documentation

- Explain dedicated API accounts, read-only and management roles, and the
  difference between router authentication and HTTPS certificate verification.
- Test that backend installation/startup adds no TCP/UDP listener or changes to
  web-server, login or network configuration in clean/headless environments.

## [0.5.0] - 2026-12-07

### Added

- Allow capable mobile clients to save the scheduled down-time switch in the
  profile transaction while retaining stored hours and daily allowances.

### Changed

- Rename the router packages to `profiletime` and `luci-app-profiletime`.
  Preserve profiles, stored usage, configuration paths and RPC interfaces
  through the documented one-time package migration.
- Link the LuCI companion-app section to the ProfileTime website.

## [0.4.0-r9] - 2026-10-23

### Added

- Add a per-profile down-time switch in LuCI. Disabling scheduled pauses
  preserves saved hours while daily budgets and manual blocks remain active.
  Existing profiles retain their previous behavior until explicitly changed.
- Expose the down-time flag in profile edit snapshots without changing existing
  profile-write requests.

## [0.4.0-r8] - 2026-10-22

### Changed

- Separate daily allowance and scheduled down time in the LuCI profile editor,
  with compact, distinct overview columns and an advanced detection section.
- Rename visible bedtime labels to down time, including daytime scheduling
  guidance, while retaining existing UCI/RPC keys and enforcement behavior.

## [0.4.0-r7] - 2026-10-05

### Fixed

- Expire unconfirmed activity candidates at the same idle timeout as active
  sessions, preventing periodic background bursts from charging the intervening
  silent minutes. Discard candidates when the clock moves backwards. Preserve
  short buffering gaps and per-device cumulative accounting.
- Release the engine lock when CLI output is interrupted by a closed pipe,
  so a truncated diagnostic read cannot stop subsequent usage sampling.

## [0.4.0-r6] - 2026-09-08

### Added

- Discreet LuCI footer credits with the maintainer GitHub profile, OpenWrt/LuCI
  acknowledgements, source and licence links, and independent-project wording.

## [0.4.0-r5] - 2026-09-08

### Fixed

- Render discovered device names, profile notifications and RPC error/version
  text through LuCI text nodes instead of HTML interpretation, including
  DynamicList selected labels. Add malicious-markup regression coverage.

## [0.4.0-r4] - 2026-09-08

### Fixed

- Refuse unsafe or symlinked runtime/persistent state directories and entries
  before writing router state.
- Stage profile creation/editing and quick flags in an isolated UCI directory; reject pending
  local edits, check staging/commit failures and verify rollback outcomes.
- Reject profile-name control characters that would corrupt status rows.

### Development

- Add mandatory full SDK dependency/minification, secret and shell-analysis
  CI gates, plus a security/OpenWrt conformance review and promotion checklist.

- Add transport-level ACL and failure-path regression checks; record M4
  security and OpenWrt conformance review requirements.

## [0.4.0-r3] - 2026-09-07

### Added

- API 1.6 revision-bound profile ordering, with exact-permutation validation,
  isolated staging and verified configuration/policy restoration on failure.
- Persist existing anonymous profile identifiers when ordering so usage and
  temporary credits stay attached to the same profiles.
- Tracked M3/M4 public release roadmap and explicit device/distribution gates.

## [0.3.0-r2] - 2026-09-07

### Added

- Mobile API 1.5 transactional profile deletion: expected
  revision, write ACL, policy refresh and verified restoration on failure.
- Remove a deleted profile's live and persisted counters under the engine lock,
  preserving device diagnostics and every other profile's state.

## [0.2.0-r1] - 2026-09-06

### Added

- Mobile API contract 1.4 adds transactional profile creation with the same
  revision check, device-assignment validation and rollback guarantees as
  existing profile edits.
- Successful profile writes return the affected UCI section so clients can
  verify and open newly created profiles without guessing router identifiers.

## [0.1.0-r4] - 2026-09-06

### Added

- Mobile API contract 1.3 adds an edit snapshot and a backend-owned profile
  update transaction with an expected configuration revision.
- Profile updates validate the complete configuration, reject stale drafts and
  duplicate device assignments, serialize with other OWRTPC actions, and
  restore the prior configuration if policy application fails.

## [0.1.0-r3] - 2026-09-03

### Added

- Mobile API contract 1.2 exposes each configured device's diagnostic usage
  counter inside its profile status, enabling a read-only profile detail view.
- Advertise the optional `device-usage` capability to compatible clients.

## [0.1.0-r2] - 2026-09-01

### Added

- Show the installed OWRTPC core version at the bottom of the main LuCI page,
  using the existing authenticated capabilities RPC without exposing the
  independently packaged LuCI version.
- Keep the main interface usable when the optional version lookup is
  temporarily unavailable.

## [0.1.0-r1] - 2026-09-01

### Release

- Publish the first GitHub release of the standalone `owrtpc` backend and the
  optional `luci-app-owrtpc` interface.
- Promote the tested alpha package series to version 0.1.0. APK version
  ordering treats `0.1.0-r1` as newer than `0.1.0_alpha1-r26`, so existing
  split installations can upgrade normally without removing packages or data.
- Retain the r26 parental-control behavior and stable signing key unchanged.

## [0.1.0_alpha1-r26] - 2026-08-31

### Fixed

- Numeric quick-time actions now grant the selected amount as usable time from
  current consumption instead of storing a fixed bonus relative to the daily
  allowance. Repeating `+4h`, or selecting `+1h` after `+4h`, therefore resets
  the remaining temporary time to the latest selection rather than leaving an
  already exhausted limit or accumulating both actions.
- An unused daily allowance is never shortened by a quick-time action, and
  bedtime continues to take priority over every temporary extension.
- LuCI now reports `Unlimited today` in the Remaining column while All Day is
  active instead of exposing the backend's unlimited sentinel as zero.

### Changed

- LuCI describes numeric overrides as an active temporary extension rather
  than displaying their internal persisted offset from the base allowance.

## [0.1.0_alpha1-r25] - 2026-08-31

### Changed

- Daily allowances now use explicit Monday–Thursday and Friday–Sunday periods.
- Bedtime independently uses Sunday–Thursday and Friday–Saturday nights,
  anchored to the evening when an overnight window starts.
- LuCI names every day range instead of conflating both policies under generic
  weekday/weekend labels.
- Mobile API contract 1.1 adds `schedule-periods` capability plus explicit
  `allowance_period` and `bedtime_period` status fields.

### Compatibility

- New period-specific UCI options take precedence while existing `weekday_*`,
  `weekend_*` and original unscheduled options remain supported as fallbacks.

## [0.1.0_alpha1-r24] - 2026-08-28

### Added

- Authenticated `owrtpc.capabilities` V1 handshake for the mobile client,
  including API compatibility, backend version, supported features and the
  router-authoritative date/timezone.
- Read-only ACL coverage and package, policy, smoke and lifecycle tests for the
  new capability method.

### Documentation

- Mobile application architecture, HTTPS certificate-pairing flow, JSON-RPC
  contract, read model, accessibility requirements and delivery roadmap.

## [0.1.0_alpha1-r23] - 2026-08-26

### Added

- Full OWRTPC reset on the main LuCI page, using the standard modal and
  destructive button style, typed confirmation and write-only RPC permission.
- Backend `reset` RPC and `owrtpcctl reset --confirm`: stop accounting, drain
  engine operations, clear profiles/counters/bonuses, restore shipped defaults,
  replace only OWRTPC firewall rules and restart the service without a reboot.
- Reject missing confirmation, concurrent resets, pending OWRTPC UCI changes,
  active OWRTPC rollback snapshots and symlinked state directories. Keep router
  configuration, discovery sources, signing keys, backups and system logs.
- Tests for cancellation, permissions, errors, actual headless reset and state
  not returning after a same-day service restart.

### Fixed

- Replace OWRTPC's nftables table in one atomic batch, avoiding a transient
  missing policy during reset/startup and retaining the old policy on failure.
  Generated parental-control rules and accounting decisions are unchanged.

## [0.1.0_alpha1-r22] - unreleased

### Changed

- Split the monolith into standalone `owrtpc` and optional `luci-app-owrtpc`,
  both maintained in `owrtpc/core`. The future `owrtpc/mobile` remains deferred.
- Move service, CLI, UCI, firewall integration, shared RPCs and ACLs into the
  backend without changing parental-control rules or accounting algorithms.
- Declare actual device-discovery dependencies, retain legacy ACL grants,
  and add an explicit backed-up migration from the old package owner.
- Preserve UCI as a conffile and persistent counters in the sysupgrade keep list.
- Build and verify both packages; enforce DCO and successful exact-commit CI
  before stable-key release signing. Add real APK lifecycle tests.
- Add a LuCI-generated translation template; no hand-written translations.

## Previous MVP development

### Added

- Profile-based parental-control configuration in LuCI.
- Exclusive device-to-profile assignment.
- Independent daily allowances measured cumulatively in device-minutes.
- Bedtime windows, including windows that cross midnight.
- Immediate profile block and unblock actions.
- nftables/firewall4 enforcement and periodic usage checkpoints.
- Local shell tests and an OpenWrt userspace Docker smoke-test environment.
- Separate weekday and weekend allowances and bedtime windows.
- Stable OWRTPC signing key support for individually signed APK artifacts.
- Explicit Block/Unblock action buttons in each profile row.
- Constrained device autocomplete with prefix search across friendly names,
  hostnames, IP addresses, and MAC addresses.
- Device labels enriched with LuCI host hints, including configured DHCP names.
- The autocomplete search field accepts arbitrary text without validation
  banners; only listed devices can be selected and devices assigned elsewhere
  are hidden.
- Optional GL.iNet client aliases from `/etc/config/gl-client`, with graceful
  fallback to standard OpenWrt host hints and DHCP leases.
- Mutually exclusive same-day +1h, +4h and All Day actions: the most recent choice replaces the previous one and is discarded at bedtime or day rollover.
- Profile rows show friendly device names before MAC addresses when a name is available.
- Native LuCI notifications for successful and failed profile quick actions.
- Automatic burst-aware activity sessions for time-limited profiles, including
  candidate confirmation, buffering-gap tolerance and discarded idle tails.
  Unlimited profiles skip session calculations entirely.
- A 128 KiB default activity threshold with automatic migration from the former
  1 KiB default and optional per-profile sensitivity presets.
- Per-device diagnostic usage attribution, activity-state snapshots and
  low-volume session transition logging; profile enforcement remains cumulative.
- Native LuCI time-action ComboButton and immediate Enable/Disable profile action.
- Disabled profiles now bypass bedtime, quota and manual blocking completely and
  do not reserve their devices during firewall-policy generation.
- Selecting a ComboButton time choice executes it immediately.
- Profile dialogs now use the standard LuCI staged-change workflow: Save records
  pending UCI changes, the native Unsaved Changes indicator tracks them, and
  Save & Apply commits them permanently.

### Changed

- Release builds now require a clean main checkout matching the live
  origin/main commit. Packaging uses a committed source snapshot and preserves
  checksum and source-commit sidecars without overwriting existing artifacts.
- Recover the final source changes previously distributed as r15-r20 test
  APKs; those historical binaries remain unchanged and are not retagged.
