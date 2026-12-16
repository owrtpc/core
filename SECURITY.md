# Security policy

## Supported versions

ProfileTime is early-stage software; check the current core release below. Security fixes
are developed on `main` and distributed in subsequent releases; there is no
long-term support or backport commitment for older releases. Check the
[release notes](https://github.com/owrtpc/core/releases) for available fixes.
Use [mobile support](https://github.com/owrtpc/mobile-support/security/policy)
for issues affecting the companion app. The iOS app is available on the
[App Store](https://apps.apple.com/app/id6845451185).

The [release security and OpenWrt review](docs/RELEASE_REVIEW.md) records the
current audit scope, automated checks and remaining physical acceptance gates.

## Reporting a vulnerability

Please do not disclose a suspected vulnerability in a public GitHub issue.
Use GitHub's **Report a vulnerability** form in the repository Security tab.
If private vulnerability reporting is not available, contact the maintainer
using the email address in the package Makefile.

Include the affected revision, OpenWrt release, reproduction steps and impact.
Do not include credentials, configuration backups, public IP addresses or real
device MAC addresses unless they are essential and have been redacted where
possible.

You should receive an acknowledgement within seven days. A remediation and
disclosure timeline will be agreed after the report has been reproduced and
assessed.

If you suspect active exploitation or a serious incident, flag it immediately
in the private report and include when you first observed it. The seven-day
acknowledgement target is separate from urgent triage and any legal reporting
deadlines. Do not wait for acknowledgement to protect affected systems.
