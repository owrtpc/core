# OpenWrt contribution and independent release paths

Reviewed 2026-09-08. This is a preparation record, not an OpenWrt approval.
M3 is accepted; public release gates remain tracked in M4.

## Independent distribution

OpenWrt supports custom source feeds and separately distributed packages. An
independent ProfileTime release does not require its packages to be merged into an
OpenWrt repository first. We remain responsible for licensing, signed artifacts,
compatibility evidence, maintenance, security and truthful branding. The ProfileTime
naming/trademark question must be resolved before promotion.

Mobile store review is a separate process managed by Apple and Google. Acceptance
of a router package does not approve its companion app for either store.

## Inclusion in the OpenWrt feeds

1. Resolve naming before choosing permanent public package and app identities.
2. Confirm source-feed placement and dependencies. The normal candidate split is
   backend in `openwrt/packages`, web interface in `openwrt/luci`. Verify that the candidate works with the
   backend installed alone before submitting the pair.
3. Prepare focused pull requests against the development branches, following the
   target repository's current contribution rules. Declare licence, maintainer,
   dependencies and immutable source revision; provide SDK build/runtime evidence
   and install/upgrade/removal behavior. Use real-name matching DCO sign-offs.
4. Respond to CI and maintainer review, revise as requested and obtain merge
   acceptance. A passing local test suite does not guarantee acceptance.
5. Track the branches and architectures where builds are actually available.
   New packages are not added to existing stable release branches under the
   current packages/LuCI rules, so merge does not promise immediate availability
   on users' installed stable firmware.
6. Maintain the package and respond to defects, security reports and dependency
   changes after inclusion.

No upstream PR or message to OpenWrt maintainers has been sent. Feed inclusion
can proceed separately from our independently distributed V1 once our release
gates pass; it is not a prerequisite for that distribution channel.

## ProfileTime dependency decision

The original 0.5.2 packages used `rpcd-mod-luci` for device names. Its feed
placement prevented submitting that backend as-is to `openwrt/packages`.
The replacement discovery API collects names from standard OpenWrt DHCP
configuration and leases and keeps the MAC available for every device.

Prepare the backend for `openwrt/packages` and the optional interface for
`openwrt/luci` once the independent core and migration have passed validation.
The LuCI submission then depends on the backend submission. The earlier
candidate that co-located both packages is a historical draft.

## Other preparation checks

- Review licence notices, immutable source archives and package metadata against
  the selected repository's current rules.
- Submit focused new commits with real-name DCO; do not rewrite public history to
  conceal older nickname sign-offs.
- Prepare LuCI translations through the project's Weblate workflow.
- Keep the documented firmware scope and final release security evidence current.
- Keep trademark clearance separate from technical review or feed acceptance.

## Primary references

- [Custom OpenWrt feeds](https://openwrt.org/docs/guide-developer/feeds)
- [Packages contribution rules](https://github.com/openwrt/packages/blob/master/CONTRIBUTING.md)
- [LuCI contribution rules](https://github.com/openwrt/luci/blob/master/CONTRIBUTING.md)
- [Trademark policy](https://openwrt.org/trademark)
- [ProfileTime conformance and release gates](RELEASE_REVIEW.md)
