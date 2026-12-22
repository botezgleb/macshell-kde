# MacShell KDE port (sourced by startplasma in every Plasma session, before KWin starts).
# The lock screen's shell package: MacShell's macOS-style one in the MacShell session; set back to Plasma's own in
# every other session (the systemd user environment can keep the value from an earlier MacShell login, and
# plasmashell reads the same variable).
if [ "$DESKTOP_SESSION" = macshell-kde ] && [ -e "$HOME/.local/share/plasma/shells/org.macshell.lockscreen/metadata.json" ]; then
    export PLASMA_DEFAULT_SHELL=org.macshell.lockscreen
else
    export PLASMA_DEFAULT_SHELL=org.kde.plasma.desktop
fi
