'use strict';
// SPDX-License-Identifier: GPL-3.0-or-later
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const root = path.resolve(__dirname, '..');
const read = file => fs.readFileSync(path.join(root, file), 'utf8');
const core = read('profiletime/Makefile');
const ui = read('luci-app-profiletime/Makefile');
const packageVersion = core.match(/^PKG_VERSION:=(.+)$/m)[1];
const packageRelease = core.match(/^PKG_RELEASE:=(\d*)$/m)[1];
const packageLabel = packageRelease ? `${packageVersion}-r${packageRelease}` : packageVersion;
assert.match(core, /include \$\(INCLUDE_DIR\)\/package.mk/);
for (const dep of ['rpcd', 'firewall4', 'nftables-json', 'jshn', 'jsonfilter', 'uci', 'ubus', 'ucode', 'ucode-mod-fs', 'ucode-mod-uci'])
	assert.ok(core.match(/^  DEPENDS:=(.*)$/m)[1].split(/\s+/).includes('+' + dep), dep);
assert.doesNotMatch(core.match(/^  DEPENDS:=(.*)$/m)[1], /\+(?:luci-|rpcd-mod-luci)/);
assert.match(ui, /LUCI_DEPENDS:=\+luci-base \+profiletime/);
assert.match(core, /define Package\/profiletime\/conffiles\n\/etc\/config\/profiletime\nendef/);
function files(dir) {
	return fs.readdirSync(path.join(root, dir), { recursive: true })
		.filter(f => fs.statSync(path.join(root, dir, f)).isFile()).sort();
}
assert.deepEqual(files('luci-app-profiletime/root'), ['usr/share/licenses/luci-app-profiletime/LICENSE', 'usr/share/luci/menu.d/luci-app-profiletime.json', 'usr/share/rpcd/acl.d/luci-app-profiletime.json']);
assert.equal(read('profiletime/LICENSE'), read('LICENSE'));
assert.equal(read('luci-app-profiletime/root/usr/share/licenses/luci-app-profiletime/LICENSE'), read('LICENSE'));
assert.match(core, /PKG_LICENSE:=GPL-3\.0-or-later/);
assert.match(ui, /PKG_LICENSE:=GPL-3\.0-or-later/);
assert.ok(core.includes('$(INSTALL_DATA) ./LICENSE $(1)/usr/share/licenses/profiletime/LICENSE'));
const backendFiles = files('profiletime/files');
assert.ok(backendFiles.includes('usr/libexec/rpcd/profiletime'));
assert.ok(backendFiles.includes('etc/init.d/profiletime'));
const prerm = core.match(/^define Package\/profiletime\/prerm$([\s\S]*?)^endef$/m)[1];
assert.doesNotMatch(prerm, /profiletimectl\s+deactivate/);
assert.match(prerm, /\/usr\/share\/profiletime\/firewall\.include/);
assert.match(read('profiletime/files/etc/init.d/profiletime'), /stop_service\(\)\s*\{\s*\/usr\/sbin\/profiletimectl deactivate/);
assert.ok(!backendFiles.some(f => f.includes('luci/') || f.includes('htdocs/')));
const acl = JSON.parse(read('profiletime/files/usr/share/rpcd/acl.d/profiletime.json'));
assert.deepEqual(Object.keys(acl), ['profiletime']);
const menu = JSON.parse(read('luci-app-profiletime/root/usr/share/luci/menu.d/luci-app-profiletime.json'));
assert.deepEqual(menu['admin/services/profiletime'].depends.acl, ['profiletime', 'luci-app-profiletime']);
const uiAcl = JSON.parse(read('luci-app-profiletime/root/usr/share/rpcd/acl.d/luci-app-profiletime.json'))['luci-app-profiletime'];
assert.deepEqual(uiAcl.write.uci, ['profiletime']);
assert.deepEqual(uiAcl.read.uci, ['firewall']);
assert.ok(!Object.hasOwn(acl.profiletime.write, 'uci'));
assert.deepEqual(acl.profiletime.read.ubus.uci, ['get']);
assert.deepEqual(acl.profiletime.read.uci, ['profiletime']);
assert.ok(!Object.hasOwn(acl, 'unauthenticated'));
assert.ok(!Object.hasOwn(acl.profiletime.read.ubus, 'luci-rpc'));
assert.ok(acl.profiletime.read.ubus.profiletime.includes('capabilities'));
assert.ok(acl.profiletime.read.ubus.profiletime.includes('devices'));
assert.ok(!acl.profiletime.write.ubus.profiletime.includes('devices'));
assert.ok(acl.profiletime.read.ubus.profiletime.includes('edit_snapshot'));
assert.ok(acl.profiletime.write.ubus.profiletime.includes('reset'));
assert.ok(acl.profiletime.write.ubus.profiletime.includes('profile_apply'));
assert.ok(acl.profiletime.write.ubus.profiletime.includes('profile_create'));
assert.ok(acl.profiletime.write.ubus.profiletime.includes('profile_delete'));
assert.ok(!acl.profiletime.read.ubus.profiletime.includes('profile_delete'));
assert.ok(acl.profiletime.write.ubus.profiletime.includes('profiles_reorder'));
assert.ok(!acl.profiletime.read.ubus.profiletime.includes('profiles_reorder'));
assert.ok(!acl.profiletime.read.ubus.profiletime.includes('reset'));
const rpcPlugin = read('profiletime/files/usr/libexec/rpcd/profiletime');
for (const value of [
	"json_add_string api 'profiletime-mobile'",
	'json_add_int major 1',
	'json_add_int minor 8',
	"json_add_string '' 'profiles.read'",
	"json_add_string '' 'profiles.write'",
	"json_add_string '' 'quick-actions'",
	"json_add_string '' 'device-discovery'",
	"json_add_string '' 'uci-apply-confirm'",
	"json_add_string '' 'schedule-periods'",
	"json_add_string '' 'device-usage'",
	"json_add_string '' 'profile-edit-transaction'",
	"json_add_string '' 'profile-create-transaction'",
	"json_add_string '' 'profile-delete-transaction'"
]) assert.ok(rpcPlugin.includes(value), value);
assert.match(rpcPlugin, /json_add_array devices/);
assert.match(rpcPlugin, /"\$PROFILETIME_CTL" diagnostics/);
assert.equal(ui.match(/^PKG_VERSION:=(.+)$/m)[1], packageVersion);
assert.equal(ui.match(/^PKG_RELEASE:=(\d*)$/m)[1], packageRelease);
assert.ok(ui.includes(`LUCI_EXTRA_DEPENDS:=profiletime (>=${packageLabel})`));
const profileView = read('luci-app-profiletime/htdocs/luci-static/resources/view/profiletime/profiles-v2.js');
assert.match(profileView, /method: 'capabilities'/);
assert.match(profileView, /ProfileTime core version %s/);
for (const option of [
	'mon_thu_daily_minutes', 'fri_sun_daily_minutes',
	'sun_thu_bedtime_start', 'sun_thu_bedtime_end',
	'fri_sat_bedtime_start', 'fri_sat_bedtime_end'
]) assert.ok(profileView.includes(`s.option(form.Value, '${option}'`), option);
for (const legacyOption of [
	'weekday_daily_minutes', 'weekend_daily_minutes',
	'weekday_bedtime_start', 'weekday_bedtime_end',
	'weekend_bedtime_start', 'weekend_bedtime_end'
]) assert.ok(!profileView.includes(`s.option(form.Value, '${legacyOption}'`), legacyOption);
for (const [dir, prefix] of [['profiletime/files', ''], ['scripts', ''], ['docker', '']]) {
	for (const file of files(dir)) {
		const text = read(dir + '/' + file);
		if (!text.startsWith('#!/bin/sh')) continue;
		const result = spawnSync('sh', ['-n', path.join(root, dir, prefix, file)], { encoding: 'utf8' });
		assert.equal(result.status, 0, result.stderr);
	}
}
const ciTest = spawnSync('python3', ['-B', '-c', `
import importlib.util
spec = importlib.util.spec_from_file_location('ci', 'scripts/check-ci.py')
ci = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ci)
sha = 'a' * 40
ok = dict(head_sha=sha, head_branch='main', event='push', path='.github/workflows/ci.yml',
          run_number=1, status='completed', conclusion='success', html_url='https://github.com/owrtpc/core/actions/runs/1')
assert ci.verify({'workflow_runs': [ok]}, sha) == ok['html_url']
for runs in ([], [dict(ok, head_sha='b'*40)], [dict(ok, event='pull_request')],
             [dict(ok, status='in_progress')], [dict(ok, conclusion='failure')],
             [ok, dict(ok, run_number=2, conclusion='failure')],
             [ok, dict(ok, run_attempt=2, conclusion=None)]):
    try:
        ci.verify({'workflow_runs': runs}, sha)
    except ValueError:
        pass
    else:
        raise AssertionError(runs)
`], { cwd: root, encoding: 'utf8' });
assert.equal(ciTest.status, 0, ciTest.stderr);
// Refuse unsupported runtime hosts before downloads/builds. A Docker failure
// must also propagate, rather than masquerading as an architecture mismatch.
fs.mkdirSync(path.join(root, 'tmp'), { recursive: true });
const hostTest = fs.mkdtempSync(path.join(root, 'tmp', 'ci-host-test.'));
try {
	for (const [body, status, error] of [
		['echo x86_64', 1, /require a native ARM64 Docker host/],
		['echo "Docker unavailable" >&2; exit 42', 42, /Docker unavailable/]
	]) {
		fs.writeFileSync(path.join(hostTest, 'docker'), '#!/bin/sh\n' + body + '\n', { mode: 0o755 });
		const result = spawnSync('sh', ['scripts/ci-packages.sh'], {
			cwd: root, encoding: 'utf8', env: { ...process.env, PATH: hostTest + ':' + process.env.PATH }
		});
		assert.equal(result.status, status, result.stderr);
		assert.match(result.stderr, error);
	}
} finally {
	fs.rmSync(hostTest, { recursive: true, force: true });
}
// Simulate download failures without a network or a real firmware image.
const fetchTest = fs.mkdtempSync(path.join(root, 'tmp', 'ci-fetch-test.'));
try {
	const digest = require('node:crypto').createHash('sha256').update('verified').digest('hex');
	fs.writeFileSync(path.join(fetchTest, 'curl'), `#!/bin/sh
while [ "$1" != -o ]; do shift; done
case "$3" in
	https://downloads.openwrt.org/*) printf partial > "$2"; exit 28 ;;
	https://mirror.math.princeton.edu/pub/openwrt/*) printf '%s' "$BODY" > "$2" ;;
	*) exit 1 ;;
esac
`, { mode: 0o755 });
	for (const body of ['corrupt', 'verified']) {
		const result = spawnSync('sh', [path.join(root, 'scripts/fetch-openwrt.sh'), 'sdk', digest], {
			cwd: fetchTest, encoding: 'utf8',
			env: { ...process.env, BODY: body, PATH: fetchTest + ':' + process.env.PATH }
		});
		const ok = body === 'verified';
		assert.equal(result.status === 0, ok, result.stderr);
		assert.deepEqual(fs.readdirSync(fetchTest).sort(), ok ? ['curl', 'sdk'] : ['curl']);
	}
	assert.equal(fs.readFileSync(path.join(fetchTest, 'sdk'), 'utf8'), 'verified');
} finally {
	fs.rmSync(fetchTest, { recursive: true, force: true });
}
console.log('ok - package boundaries, dependency declarations, ACLs, shell syntax and CI gate');
