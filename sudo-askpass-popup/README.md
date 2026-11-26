# sudo-askpass-popup

A graphical sudo prompt for Omarchy. When a script or tool runs `sudo -A`, sudo calls the program named in `SUDO_ASKPASS` to get the password. This helper opens a small floating Omarchy terminal with a masked password field (using [gum](https://github.com/charmbracelet/gum), falling back to `read -s` if gum is missing).

The password is handed back to sudo through a temporary named pipe (mode 600, in a private `mktemp -d` directory under `$XDG_RUNTIME_DIR`) that is deleted when the helper exits. It never touches the disk.

Pressing Esc or Ctrl-C, submitting an empty field, or closing the window hands sudo nothing: the helper exits at once and sudo stops with "no password was provided", without re-prompting. (PAM still logs that as one failed authentication for `pam_faillock`, as any abandoned sudo prompt is.) If the window never opens at all, the helper gives up after 180 seconds.

This is useful because tools that cannot read a terminal (editors, AI coding agents, background scripts) otherwise have no way to ask for a sudo password. Omarchy 4.5 ships a polkit agent (`omarchy.polkit`), but that only answers `pkexec` and other polkit requests, not `sudo`.

## Install

```bash
install -m 700 sudo-askpass-popup ~/.local/bin/
```

## Use

```bash
SUDO_ASKPASS=$HOME/.local/bin/sudo-askpass-popup sudo -A <command>
```

Or export `SUDO_ASKPASS` in your shell profile and just use `sudo -A`.

## Notes

- The message shown in the window ("Authentication required.") is just a label. Change it to whatever suits you.
- The terminal window uses the app ID `org.omarchy.terminal`, so Omarchy's floating terminal rules apply to it.
