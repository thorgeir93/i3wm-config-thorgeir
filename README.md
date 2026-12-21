# i3wm-config-thorgeir
i3 window manager configuration

## Install

The i3 config is deployed by symlinking `~/.config/i3` to this repo:

```
ln -sf "$(pwd)" ~/.config/i3
```

## Multi-monitor (autorandr)

Workspaces are assigned to outputs in `config` with priority lists
(`$screen_left`, `$screen_right`, `$screen_laptop`, `$screen_extra`), so one
config covers the work dock, home office and laptop-only setups.

i3 only places a workspace on its output the first time it is shown, so two
helpers move existing workspaces back when the outputs change:

- `autorandr/postswitch.d/10-i3-workspaces` runs `microprograms/i3_place_workspaces.sh`
  after every autorandr profile switch. `20-wallpaper` repaints the wallpaper.
- `microprograms/i3_output_watcher.sh` is started by i3 and re-places the
  workspaces when a monitor is plugged in or wakes up. `$mod+Shift+m` does it manually.

Link the global hooks into place:

```
mkdir -p ~/.config/autorandr/postswitch.d
for h in autorandr/postswitch.d/*; do ln -sf "$(pwd)/$h" ~/.config/autorandr/postswitch.d/; done
```

The autorandr profiles themselves (`config`, `setup`) are **not** tracked:
`setup` is an EDID fingerprint tied to specific monitors, and output names may
differ on another distro. Recreate each profile once with
`autorandr --save <name>` while the monitors are connected.

## Dock power warning

`microprograms/dock-power-watch.sh` warns when the laptop is docked but not
charging (HP firmware then throttles the CPU). i3 starts it from
`~/.local/bin`, so link it there:

```
mkdir -p ~/.local/bin
ln -sf "$(pwd)/microprograms/dock-power-watch.sh" ~/.local/bin/dock-power-watch.sh
```

## System files (`etc/`)

Copies of files from `/etc`, in the same layout. They are copied, not
linked, because they belong to root:

| File | Purpose |
|---|---|
| `udev/rules.d/50-zsa.rules` | Access to ZSA keyboards (flashing with Keymapp) |
| `udev/rules.d/99-keyboard.rules` | Turn the caps/esc swap off while the external keyboard is plugged in (runs scripts in `~/bin/swap_caps_esc/`) |
| `X11/xorg.conf.d/00-keyboard.conf` | Icelandic keyboard layout (on Ubuntu, `localectl set-x11-keymap is` writes this) |
| `X11/xorg.conf.d/30-touchpad.conf` | Tap to click |
| `systemd/system/autorandr.service.d/10-settle.conf` | Makes the autorandr hotplug service reliable when a monitor wakes up |

```
sudo cp -r --no-preserve=ownership etc/* /etc/
sudo udevadm control --reload && sudo systemctl daemon-reload
```

## Packages

`packages/manjaro-native.txt` and `packages/manjaro-aur.txt` are the
explicitly installed packages from Manjaro (`pacman -Qqen` / `pacman -Qqem`),
kept as a reference when setting up another distro. Package names differ on
Ubuntu, so they are not an install list.

## Audio (WirePlumber auto-profile)

WirePlumber's default ALSA monitor script hardcodes `api.acp.auto-profile`
and `api.acp.auto-port` to `false` for every sound card, which breaks
automatic switching between the Speaker and Headphones profiles when you
plug/unplug wired headphones. `wireplumber/wireplumber.conf.d/51-alsa-auto-profile.conf`
overrides this back to `true` for the built-in card.

```
mkdir -p ~/.config/wireplumber/wireplumber.conf.d
ln -sf "$(pwd)/wireplumber/wireplumber.conf.d/51-alsa-auto-profile.conf" \
  ~/.config/wireplumber/wireplumber.conf.d/51-alsa-auto-profile.conf
systemctl --user restart wireplumber
```

The rule matches on `device.name`, which is derived from this laptop's PCI
bus path (`alsa_card.pci-0000_00_1f.3-platform-skl_hda_dsp_generic`) — on
different hardware this will be a different string. After a fresh install
or on a new machine, run `pactl list cards` to find the new `device.name`
and update the match, or the rule silently won't apply to anything.
Verify it worked with:

```
pactl list cards | grep -E 'auto-profile|auto-port|Active Profile'
```
