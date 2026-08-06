# i3wm-config-thorgeir
i3 window manager configuration

## Install

The i3 config is deployed by symlinking `~/.config/i3` to this repo:

```
ln -sf "$(pwd)" ~/.config/i3
```

## Multi-monitor (autorandr)

`autorandr/work/postswitch` is an [autorandr](https://github.com/phillipberndt/autorandr)
hook for the `work` profile. It moves workspace 6 onto the external monitor
(DP-1-2) after the profile loads, because i3's `workspace ... output` directives
only place a workspace the first time it is shown — an existing workspace on the
laptop panel won't relocate on its own.

Symlink it into place (the exec bit is preserved by git):

```
mkdir -p ~/.config/autorandr/work
ln -sf "$(pwd)/autorandr/work/postswitch" ~/.config/autorandr/work/postswitch
```

The autorandr profile's `config` and `setup` files are intentionally **not**
tracked here — `setup` is an EDID fingerprint tied to specific physical
monitors. On a new machine/monitor set, recreate the profile once with
`autorandr --save work` (with the monitors connected), then the hook above
applies on every `autorandr --load work`.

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
