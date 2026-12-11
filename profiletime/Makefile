# SPDX-License-Identifier: GPL-3.0-or-later

include $(TOPDIR)/rules.mk

PKG_NAME:=profiletime
PKG_VERSION:=0.5.3
PKG_RELEASE:=
PKG_LICENSE:=GPL-3.0-or-later
PKG_LICENSE_FILES:=LICENSE
PKG_MAINTAINER:=Fabrizio Pellegrini <desmofab@gmail.com>

include $(INCLUDE_DIR)/package.mk

define Package/profiletime
  SECTION:=net
  CATEGORY:=Network
  TITLE:=ProfileTime parental control service and APIs
  URL:=https://github.com/owrtpc/core
  PKGARCH:=all
  DEPENDS:=+rpcd +firewall4 +nftables-json +jshn +jsonfilter +uci +ubus +ucode +ucode-mod-fs +ucode-mod-uci
  # Old packages own the same files and must be replaced as a pair.
  EXTRA_DEPENDS:=!owrtpc (<0.5.0), !luci-app-owrtpc (<0.5.0)
endef

define Package/profiletime/description
  Profile-based parental control with shared daily allowances, UCI configuration,
  local CLI and authenticated rpcd APIs. No LuCI web interface is required.
endef

define Package/profiletime/conffiles
/etc/config/owrtpc
/etc/owrtpc/state/
endef

define Build/Compile
endef

define Package/profiletime/preinst
#!/bin/sh
# Also reject a single transaction containing both new APKs while the old
# monolith still owns backend files. Do not rely on APK's installation order.
if grep -qx '/usr/sbin/owrtpcctl' "$${IPKG_INSTROOT}/lib/apk/packages/luci-app-owrtpc.list" 2>/dev/null; then
	echo 'Migrate the monolith first: see owrtpc/core docs/INSTALL.md' >&2
	exit 1
fi
exit 0
endef

define Package/profiletime/install
	$(INSTALL_DIR) $(1)/etc/config $(1)/etc/init.d $(1)/etc/uci-defaults
	$(INSTALL_CONF) ./files/etc/config/owrtpc $(1)/etc/config/owrtpc
	$(INSTALL_BIN) ./files/etc/init.d/owrtpc $(1)/etc/init.d/owrtpc
	$(INSTALL_BIN) ./files/etc/uci-defaults/90-owrtpc $(1)/etc/uci-defaults/90-owrtpc
	$(INSTALL_DIR) $(1)/usr/sbin $(1)/usr/libexec/rpcd
	$(INSTALL_BIN) ./files/usr/sbin/* $(1)/usr/sbin/
	$(INSTALL_BIN) ./files/usr/libexec/rpcd/owrtpc $(1)/usr/libexec/rpcd/owrtpc
	$(INSTALL_BIN) ./files/usr/libexec/owrtpc-devices $(1)/usr/libexec/owrtpc-devices
	$(INSTALL_BIN) ./files/usr/libexec/owrtpc-reset $(1)/usr/libexec/owrtpc-reset
	$(INSTALL_DIR) $(1)/usr/share/owrtpc $(1)/usr/share/rpcd/acl.d
	$(INSTALL_BIN) ./files/usr/share/owrtpc/firewall.include $(1)/usr/share/owrtpc/
	$(INSTALL_DATA) ./files/usr/share/owrtpc/lock.sh $(1)/usr/share/owrtpc/
	$(INSTALL_DIR) $(1)/usr/share/owrtpc/defaults
	$(INSTALL_DATA) ./files/etc/config/owrtpc $(1)/usr/share/owrtpc/defaults/owrtpc
	$(INSTALL_DATA) ./files/usr/share/rpcd/acl.d/owrtpc.json $(1)/usr/share/rpcd/acl.d/
	$(INSTALL_DIR) $(1)/usr/share/licenses/profiletime
	$(INSTALL_DATA) ./LICENSE $(1)/usr/share/licenses/profiletime/LICENSE
endef

define Package/profiletime/postinst
#!/bin/sh
[ -n "$$IPKG_INSTROOT" ] || /etc/init.d/rpcd reload
endef

$(eval $(call BuildPackage,profiletime))
