# Installation (OpenWrt 25.12+)

ProfileTime is distributed in two packages:

| Package | Contents | Required by |
| --- | --- | --- |
| `profiletime` | Service, policy engine, CLI, UCI, firewall integration, RPC APIs and shared ACLs | All installations |
| `luci-app-profiletime` | LuCI JavaScript, menu, permissions and translation sources | Optional web interface |

## Safe setup and recovery

Keep a trusted, unrestricted device available for router administration. Back
up your router configuration before changing firewall settings. Verify the
MAC address on your own network. Test both a pause and its removal on one
nonessential device. Check again after firmware or network changes. Other
networks and rotating addresses can bypass the policy.

If a rule blocks legitimate access, use the unrestricted device to disable the
affected profile in LuCI. Check connectivity again. On Core 0.5.6 through 0.5.8, if all
ProfileTime rules need to be lifted temporarily, an administrator with local
SSH access can run `/etc/init.d/profiletime stop`. This suspends **all**
ProfileTime restrictions. Correct the configuration before running
`/etc/init.d/profiletime start` and verify the result. Stopping the service
does not disable boot startup. Avoid a full reset, which erases profiles.
If the router itself is unreachable, use its documented recovery procedure.

## Install from the package list

In LuCI, open **System > Software**, update the package list and search for
`profiletime`. If it appears, install it. For the web interface, also install
`luci-app-profiletime` if available, then open **Services > ProfileTime**.

If the core does not appear, use the signed packages below.

## Install signed packages manually

Download the core APK and, optionally, the matching LuCI APK from the same
[GitHub release](https://github.com/owrtpc/core/releases/latest). OpenWrt's
configured feeds must provide the packages' dependencies.

### Verify the packages

Save a router configuration backup and keep the previous APK for recovery.
Verify each APK's `.sha256` against the supplied file on your computer. Keep
its `.buildinfo` alongside it. Trust the existing ProfileTime release public key
once on the router. Copy the public key and downloaded APKs to `/tmp` over SSH,
then run the commands below with your release filenames:

```sh
cp /tmp/owrtpc-release.pem /etc/apk/keys/owrtpc-release.pem
chmod 0644 /etc/apk/keys/owrtpc-release.pem
apk update
apk verify /tmp/profiletime-0.5.8.apk
# If you downloaded the LuCI package:
apk verify /tmp/luci-app-profiletime-0.5.8.apk
```

Use the [release public key](../keys/owrtpc-release.pem). Keep signature verification enabled.

### Install over SSH

```sh
apk add /tmp/profiletime-0.5.8.apk
# Optional:
apk add /tmp/luci-app-profiletime-0.5.8.apk
```

For a backend-only installation, stop after the first command. Local CLI and
ubus APIs are available; installation does not expose a new HTTP endpoint or
configure remote access. See [API.md](API.md) for the transport boundary.
For the companion app, follow [HTTPS pairing and restricted account setup](MOBILE_SETUP.md),
including flow-offloading requirements and the core/mobile compatibility table.

### Upload through LuCI

After trusting the release public key, open **System > Software** (called
**Package Manager** on some LuCI versions), select **Upload Package**, and
upload `profiletime-0.5.8.apk`. Wait for successful installation and
resolution of its dependencies. Then upload
`luci-app-profiletime-0.5.8.apk` in a second operation. Refresh LuCI and
open **Services > ProfileTime**.

Install the core first. On an offline router, collect any missing OpenWrt
dependency APKs for its firmware and architecture. Resolve any dependency or
signature errors before retrying.

## Update ProfileTime

Version 0.5.5 starts with a new router configuration and RPC name. Earlier
profiles are not imported automatically. If you use the mobile app, check that
your installed app supports the `profiletime` API before changing the router.

Back up the router configuration and keep the previous APKs for recovery. Check
the new release notes, then use the same installation method to update the core
first and the optional LuCI package second. For manual updates, verify both
downloaded packages as above and use matching versions from the same release.

## Reset ProfileTime without reinstalling

On **Services > ProfileTime**, the **Reset ProfileTime** section contains a red
**Reset all ProfileTime data** button (standard LuCI `cbi-button-negative` styling).
The standard LuCI modal describes the consequences, offers Cancel and requires
typing `RESET ProfileTime` before enabling confirmation. A read-only account cannot
use the action. Save/apply or discard pending ProfileTime changes in all sessions
before resetting; do not edit from another tab during the operation.

This resets profiles, device assignments, counters, bonuses and ProfileTime engine
settings. Accounting stops briefly, data is erased and the service restarts
with the shipped defaults and no profiles. There are **no parental-control
blocks** until you create new profiles. The operation is immediate, not staged
behind Save & Apply, and needs neither package reinstallation nor router reboot.

Network/Wi-Fi settings, other firewall rules, DHCP/device discovery, passwords,
signing keys, existing backups and system logs remain. Export a backup first if
you may need the data; reset does not create a hidden copy of the erased data.
For a broken config that prevents the page loading, the root SSH equivalent is
`profiletimectl reset --confirm`. On any error or lost connection, check current
status before retrying: reset may have already erased data. See [API.md](API.md)
for details and concurrency limits.

## Verify the installation

```sh
apk info -e profiletime
apk info --who-owns /usr/sbin/profiletimectl
profiletimectl validate
profiletimectl status
profiletimectl diagnostics
ubus call profiletime status
ubus call profiletime devices
nft list table inet profiletime
```

## Remove the optional web interface

To remove **only** the ProfileTime interface:

```sh
apk add profiletime  # retain the backend explicitly in APK world
apk del luci-app-profiletime
```

Do not request recursive removal of the backend. Service, config, counters,
firewall include, RPC plugin, discovery dependencies and shared ACLs belong to
`profiletime` and remain installed.

When you remove `profiletime`, OpenWrt stops the service and removes the ProfileTime
firewall rules and its firewall include. Stopping the service also removes its
rules. Start the service again to enforce the configured policy.
