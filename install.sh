#!/usr/bin/env bash
# Installs or updates URL Shelf for the current user.
set -euo pipefail
cd "$(dirname "$0")"
if kpackagetool6 -t Plasma/Applet -l | grep -qx 'plasma-url-shelf'; then
    kpackagetool6 -t Plasma/Applet -u package
    echo "Updated. Reload with: systemctl --user restart plasma-plasmashell"
else
    kpackagetool6 -t Plasma/Applet -i package
    echo "Installed. Right-click the desktop, choose 'Add or Manage Widgets', then add URL Shelf."
fi
