# tpm2-autologin

Power button to desktop with no passwords: the LUKS-encrypted root is unlocked automatically by the motherboard's **TPM2** chip, and **SDDM autologin** logs you straight into the Omarchy session.

## The trade-off (read this first)

**This removes protection against anyone with physical access to the machine.** Whoever can press the power button gets a logged-in desktop. What remains is protection if the drive is removed and read in another computer, because the TPM will only release the key on this machine. Only use this if that trade-off suits you.

## How it works

- **LUKS2 keyslots.** Your passphrase stays in its existing keyslot and always works as a fallback. The TPM key is enrolled in an extra keyslot, bound to PCR 7 (Secure Boot state).
- **[mkinitcpio-zz-tpm-unlock.conf](mkinitcpio-zz-tpm-unlock.conf)** goes in `/etc/mkinitcpio.conf.d/zz-tpm-unlock.conf`. It switches the initramfs from busybox to systemd, which is what supports TPM unlock. Rather than replacing `HOOKS`, it translates the list Omarchy's drop-ins built (`udev`→`systemd`, `keymap`/`consolefont`→`sd-vconsole`, `encrypt`→`sd-encrypt`, `btrfs-overlayfs`→`sd-btrfs-overlayfs`, `resume` dropped because systemd resumes by itself), so per-machine choices such as Omarchy dropping `kms` on NVIDIA-only systems are kept. The `zz-` prefix makes it load after Omarchy's own drop-ins.
- **[limine-zz-tpm-unlock.conf](limine-zz-tpm-unlock.conf)** goes in `/etc/limine-entry-tool.d/zz-tpm-unlock.conf`. It adds the `rd.luks.*` kernel options that `sd-encrypt` reads. Omarchy's original `cryptdevice=` option is kept, so if an update ever brings back the busybox initramfs, the system still boots and simply asks for the passphrase.
- **[sddm-autologin.conf](sddm-autologin.conf)** goes in `/etc/sddm.conf.d/autologin.conf`.

## Adapt it

- Replace `<your-luks-uuid>` with the UUID of your LUKS partition: `sudo cryptsetup luksUUID /dev/<your-luks-partition>` (or `lsblk -f`).
- Replace `<your-username>` with your login name.
- No `HOOKS` editing is needed: the mkinitcpio drop-in adapts whatever list your system already has.

## Install

```bash
# 1. Install the drop-ins (after editing placeholders)
sudo install -Dm 644 mkinitcpio-zz-tpm-unlock.conf /etc/mkinitcpio.conf.d/zz-tpm-unlock.conf
sudo install -Dm 644 limine-zz-tpm-unlock.conf /etc/limine-entry-tool.d/zz-tpm-unlock.conf
sudo install -Dm 644 sddm-autologin.conf /etc/sddm.conf.d/autologin.conf

# 2. Rebuild the initramfs and boot entries, and check the rd.luks options landed
sudo limine-mkinitcpio
sudo grep -c 'rd.luks.name=' /boot/limine.conf

# 3. Reboot once and type your passphrase (the TPM is not enrolled yet)

# 4. Enroll the TPM (asks for your existing LUKS passphrase)
sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 /dev/<your-luks-partition>
```

Enroll only after the reboot in step 3. Since systemd 262, the systemd initramfs extends an "os-separator" measurement into PCR 7 before unlocking (see below). The busybox initramfs you boot with before step 1 does not, so a TPM enrolled from that boot would not match on the first systemd-initramfs boot and you would get the passphrase prompt anyway.

## Re-enrolling (when the passphrase prompt comes back)

A BIOS/firmware update or toggling Secure Boot changes PCR 7, so the TPM refuses to release the key and you get the passphrase prompt again. So does the systemd 262 upgrade: its new `systemd-pcrosseparator.service` extends an "os-separator" measurement into PCR 7 in the initrd, before cryptsetup runs, and the journal shows `TPM policy does not match current system state`. Re-enrolling once while booted fixes it, because the current PCR 7 already includes the separator. Type your passphrase, then re-enroll:

```bash
sudo systemd-cryptenroll --wipe-slot=tpm2 --tpm2-device=auto --tpm2-pcrs=7 /dev/<your-luks-partition>
```

## Snapshots

Booting a Limine btrfs snapshot keeps its writable overlay: the busybox `btrfs-overlayfs` hook is swapped for its systemd twin `sd-btrfs-overlayfs` (from `limine-mkinitcpio-hook`), which does nothing on a normal boot.

## Undo

Delete the three drop-in files, run `sudo limine-mkinitcpio`, and optionally remove the TPM keyslot with `sudo systemd-cryptenroll --wipe-slot=tpm2 /dev/<your-luks-partition>`.
