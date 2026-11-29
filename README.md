# Npack Updates

An Omarchy bar widget for checking updates to applications installed with
[npack](https://github.com/imattau/npack). It shows the check status, can check
again on demand, and opens `npack-gui` so you can review or manage applications.

## Requirements

- Omarchy with plugin and bar widget support
- `npack` available on `PATH`
- `npack-gui` available on `PATH` to open the graphical package manager
- A working npack relay configuration for update checks

The widget runs `npack update --check --user` every six hours by default. This
checks the current user's package store and does not install updates. You can
turn automatic checks off in the widget popup or request a check immediately.
The check needs network access to the configured Nostr relays. If it fails, the
widget reports an error and does not change installed packages.

## Install

Install from the public repository with Omarchy's plugin manager:

```sh
omarchy plugin add https://github.com/imattau/npack-app-updates.git --enable
```

You can also install from a local checkout using Omarchy's plugin development
workflow.

## License

This plugin is distributed under the MIT License. See [LICENSE](LICENSE).

## Install through npack

Install the package from your configured npack publisher and then activate it
in Omarchy:

```sh
npack install npub1g3vdg46zq7xpkmtdnta7l8u9684zd2p4e9wrp3xd7wv4xk7vq03svh653x/npack-omarchy-updates --user
npack-omarchy-updates-activate
```

The activation command copies the plugin into Omarchy's user plugin directory
and enables it. To remove the active plugin, run
`omarchy plugin remove case.npack-updates` before removing the npack package.
The package release workflow publishes a signed npack release when a matching
`v<version>` tag is pushed. The workflow uses the publisher key above by
default; set `NOSTR_PUBLISHER` only to override it. It uses the same five
default relays as the npack configuration, with optional `NOSTR_RELAYS`
repository variable overrides. Set `NOSTR_SECRET_KEY` in the protected
`release` environment for the matching publisher.
