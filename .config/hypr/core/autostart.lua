-- =========================================================
--____  _               _ _
-- |  _ \(_)             (_) |
-- | |_) |_| ___  ___ ___  _| |_ ___
-- |  _  | |/ __|/ __/ _ \| | __/ _ \
-- | |_) | |\__ \ (__ (_) | | |_ (_) |
-- |____/|_|____/\___\___/|_|\__\___/
-- Hyprland config - Lua Version
--
-- AUTOSTART --

hl.on("hyprland.start", function()
	hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
	hl.exec_cmd("waypaper --backend awww --restore")
	hl.exec_cmd("sh -c 'if command -v polkit-kde-authentication-agent-1 >/dev/null; then polkit-kde-authentication-agent-1; elif command -v polkit-gnome-authentication-agent-1 >/dev/null; then polkit-gnome-authentication-agent-1; elif [ -x /usr/lib/polkit-kde-authentication-agent-1 ]; then /usr/lib/polkit-kde-authentication-agent-1; fi'")
	hl.exec_cmd("sh -c 'if command -v kwalletd5 >/dev/null; then kwalletd5; elif [ -x /usr/bin/kwalletd5 ]; then /usr/bin/kwalletd5; fi'")
	hl.exec_cmd("sh -c 'command -v kwalletd6 >/dev/null && kwalletd6'")
	hl.exec_cmd("dbus-update-activation-environment --systemd --all")
	hl.exec_cmd("systemctl --user start hyprland-session.target")
	hl.exec_cmd("wl-paste --type text --watch cliphist store")
	hl.exec_cmd("wl-paste --type image --watch cliphist store")
	hl.exec_cmd("libinput-gestures")
	-- hl.exec_cmd("~/.config/scripts/spotify-notify.sh")
	-- hl.exec_cmd("blueman-applet")
	-- hl.exec_cmd('brave --enable-logging=stderr --vmodule="*key_storage*=1" 2&>1')
	hl.exec_cmd("brave --password-store=gnome-libsecret")
	hl.exec_cmd("quickshell -c topbar")
	hl.exec_cmd("quickshell -c lockscreen")
	hl.exec_cmd("quickshell -c phone")
	hl.exec_cmd("systemctl --user restart sono-guard.service")
end)
