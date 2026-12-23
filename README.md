# MacShell for KDE Plasma

A port of [MacShell](https://github.com/0-ss/MacShell) (a macOS-style Quickshell desktop that targets Hyprland only)
to **KDE Plasma 6 on Wayland**. MacShell runs as its own login session, **MacShell (KDE)**, and takes the place of
plasmashell. KWin stays the compositor. Your normal Plasma session is left as it is.

It includes the menu bar, the Dock with Liquid Glass, Launchpad, Control Center, Notification Center, Spotlight,
desktop widgets and icons, a Cmd+Tab-like switcher, the lock screen and its own System Settings.

> Status: a personal port that is still in progress. Tested on Arch Linux, Plasma 6.8, a single 1920×1080 screen
> and an NVIDIA GPU. Upstream version: 0.5.3.

## How it works on KDE

- `kde/bin/macshell-kwin-bridge`: a small D-Bus service plus a KWin script. It does the jobs that `hyprctl` does
  on Hyprland: the window list, focus, workspaces, the app menu, window snapshots for the glass, and shortcuts.
- `kde/kwin-tabbox/`: a KWin window-switcher layout that hands Alt+Tab to MacShell's switcher.
- `kde/kwin-effects/`: a Mission Control effect.
- `kde/bin/macshell-kde-look`: gives app windows a macOS look while the session runs (title bars, Kvantum or Darkly,
  GTK, icons, fonts). It saves the previous settings, and `restore` puts them back.
- `kde/bin/{hyprctl,grim,wtype,...}`: stand-ins for the Hyprland tools that the upstream code calls.

## Install (Arch Linux)

You need: `quickshell`, `plasma-desktop` 6, `kwin`, `python-dbus`, `python-gobject`, `zenity`, and,
optionally, `kvantum`, `klassy`, `darkly`, `kwin-effect-rounded-corners-git`, the MacTahoe/WhiteSur themes and the SF fonts.

```sh
git clone https://github.com/botezgleb/macshell-kde ~/macshell-kde
cd ~/macshell-kde/kde
sudo install -m644 session/macshell-kde.desktop /usr/share/wayland-sessions/
mkdir -p ~/.config/systemd/user/plasma-plasmashell.service.d ~/.config/plasma-workspace/env
cp systemd/macshell-kde.service systemd/macshell-kde-restore-look.service ~/.config/systemd/user/
cp systemd/plasmashell-skip.conf ~/.config/systemd/user/plasma-plasmashell.service.d/macshell-kde.conf
ln -sf ~/macshell-kde/kde/env/macshell-kde.sh ~/.config/plasma-workspace/env/
systemctl --user daemon-reload
systemctl --user enable macshell-kde.service macshell-kde-restore-look.service
```

Log out, then pick **MacShell (KDE)** on the login screen.

Optional, for Apple Music in Chrome: open `chrome://extensions`, turn on Developer mode, press "Load unpacked" and pick
`~/macshell-kde/kde/chrome-extension`, then reload the Apple Music tab. The players then show the song's real length and can seek
(without it the length is unknown and is not shown).

## Credits

MacShell is by Rickky ([0-ss/MacShell](https://github.com/0-ss/MacShell)), MIT license (see `LICENSE`).
The KDE port is by [@botezgleb](https://github.com/botezgleb).
Apple, macOS and SF Pro are trademarks of Apple Inc. No Apple fonts are included in this repository.
