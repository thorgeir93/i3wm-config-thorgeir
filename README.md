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
