# gdk-scale-1440p

## Symptom

GTK apps (Bambu Studio, a GTK app running under XWayland, was where I noticed it) look **double-size** on a 2560x1440 monitor running at scale 1.

## Cause

Omarchy sets `GDK_SCALE=2` by default, its HiDPI setting. On a 1440p monitor at scale 1 that doubles everything GTK draws, whether the app runs natively on Wayland or under XWayland. Non-GTK apps (Qt, Wine) ignore `GDK_SCALE`.

## Fix

In `~/.config/hypr/monitors.lua`, change the GDK scale to 1:

```lua
local omarchy_gdk_scale = 1
```

which feeds:

```lua
hl.env("GDK_SCALE", tostring(omarchy_gdk_scale))
```

**Log out and back in** to apply it. Reloading Hyprland changes its own environment, but Omarchy hands the environment to systemd only once, at Hyprland startup, and apps started from the launcher get theirs from systemd. So relaunching an app alone still gives it `GDK_SCALE=2`. To avoid logging out, update systemd's copy and then relaunch the apps:

```bash
dbus-update-activation-environment --systemd GDK_SCALE=1
```

## Check

```bash
grep -i gdk ~/.config/hypr/monitors.lua
systemctl --user show-environment | grep GDK_SCALE
```

If an Omarchy update ever rewrites `monitors.lua` and the problem returns, set it again.

Note: Steam looking large is usually Big Picture mode, which is intentional, not a scaling bug.
