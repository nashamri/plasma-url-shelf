# URL Shelf

A KDE Plasma 6 desktop widget with launchers for web addresses, files and project
folders. Copy a URL, file or folder, paste it onto the widget, and you get an icon
that opens the site or file, or a terminal in that folder.
It looks and behaves much like Plasma's Folder View.

## Features

- Paste or drag and drop web addresses, one or several at a time
- Fetches each site's title and a high-resolution icon automatically
- File launchers that open with the default application
- Folder launchers that open Konsole there, with an optional startup command
- Opens links in a new browser window, or the normal way if you prefer
- Drag to reorder
- Optional grouping by type, with files and folders apart from web links
- Custom icons from your icon theme or an image file
- Rename, edit, copy and remove links, with undo
- Adjustable title and icon size

## Requirements

- KDE Plasma 6 (developed and tested on 6.8)
- The `plasma5support` and `kiconthemes` QML modules, and Qt's `QtQuick.LocalStorage`.
  Some distributions package these separately.
- `xdg-utils`, for opening links in a new window
- Konsole, for folder launchers

## Installation

### NixOS (flake)

Add the flake to your system flake's inputs:

```nix
inputs.plasma-url-shelf = {
  url = "github:nashamri/plasma-url-shelf";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

Add `plasma-url-shelf` to the arguments of `outputs`, include the module, and rebuild:

```nix
modules = [
  plasma-url-shelf.nixosModules.default
  # ...
];
```

The flake also provides `packages.<system>.default` and `overlays.default`
(`pkgs.plasma-url-shelf`) if you would rather add the package yourself.


### Other distributions

```bash
git clone https://github.com/nashamri/plasma-url-shelf.git
cd plasma-url-shelf
./install.sh
```

To update, run `git pull && ./install.sh`, then reload Plasma.

### Add it to the desktop

Right-click the desktop, choose **Add or Manage Widgets**, and add **URL Shelf**.

If the widget doesn't appear, or still behaves like an older version, reload Plasma:

```bash
systemctl --user restart plasma-plasmashell
```

## Usage

| Action | How |
|---|---|
| Add a link | Click the widget and press <kbd>Ctrl</kbd>+<kbd>V</kbd>, right-click empty space > **Paste Web Address**, or drag a URL onto it |
| Add a file | Drag it from your file manager, or copy it (or its path) and paste. It opens with its default application. Right-click for **Open Containing Folder** |
| Add a folder | Drag it from your file manager, or copy it (or its path) and paste |
| Open a folder | Opening its icon starts a terminal there. Right-click for **Open Terminal** or **Open in File Manager** (a new window if you use Dolphin) |
| Open a folder in the file manager by default | Right-click it > **Edit** > **Open in file manager by default** |
| Set a startup command | Right-click a folder > **Edit** |
| Open | Single click, or press <kbd>Enter</kbd>. Turn off **Open items with a single click** in **Widget Settings** to follow your system setting instead |
| Group by type | Right-click empty space > **Group by Type**. Dragging then reorders within a group |
| Reorder | Drag a link to its new place |
| Copy the address | Right-click > **Copy Address**, or <kbd>Ctrl</kbd>+<kbd>C</kbd> |
| Edit name or address | Right-click > **Edit**, or <kbd>F2</kbd> |
| Set a custom icon | Right-click > **Change Icon**, then pick a theme icon or an image file (up to 2 MB) |
| Restore the site's icon | Right-click > **Use Site Icon** |
| Fetch icon and title again | Right-click > **Refresh Icon and Title** |
| Remove | Right-click > **Remove**, or <kbd>Delete</kbd> |
| Undo a removal | **Undo**, or <kbd>Ctrl</kbd>+<kbd>Z</kbd>, within 8 seconds |
| Settings | Right-click empty space > **Widget Settings** |

New-window opening works with Firefox, Chromium-based browsers and their common
variants. Other browsers open links the normal way.

### Launch commands for web links

Right-click a link > **Edit** to open it with a particular browser or profile:

| Command | Effect |
|---|---|
| `firefox -P work` | Firefox with the `work` profile |
| `chromium --profile-directory="Profile 1"` | A Chromium profile |
| `firefox --private-window` | A private window |
| `mpv %u` | Another program; `%u` stands for the address |

Without `%u`, the address is added at the end.

**Open in a new window** is on by default. For a launch command, it adds
`--new-window` when the command names a supported browser and does not already choose
a window or tab type. Unticked, the command runs as written, and the browser decides
whether that means a tab. A link you have not changed follows the widget setting.

### Startup commands

A folder can have a command such as `nix develop` or `npm run dev`. It runs in your
interactive shell when the terminal opens, and you are left in a shell afterwards.
That final shell is a new one, so changes the command makes to the shell itself, such
as `cd` or `source .venv/bin/activate`, do not carry over. Commands can only be set
in the editor; pasting or dropping never sets one.

## Privacy and storage

- Titles and icons are requested directly from each site. No third-party favicon
  service is used.
- Files and folders are linked, not copied. If you move or rename one, edit its path.
- The link list is stored in the widget's Plasma configuration, and icons in a local
  SQLite database. Removing the widget removes its list.

## Limitations

- Desktop only; there is no panel layout.
- Sites that require a login or block automated requests may not provide an icon or
  a useful title. A letter tile is shown instead, and you can set both yourself.


## Development

Preview your changes in a window, without installing the widget or restarting Plasma:

```bash
nix run .#preview
```

Run it from the top of the repository, and run it again after editing. The preview
keeps its own list of items, separate from the widget on your desktop.

The same thing without the flake command:

```bash
nix shell --inputs-from . nixpkgs#kdePackages.plasma-sdk -c plasmoidviewer -a ./package
```
