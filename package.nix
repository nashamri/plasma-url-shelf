{
  lib,
  stdenvNoCC,
  coreutils,
  gawk,
  gnused,
  util-linux,
  xdg-utils,
}:

let
  metadata = (lib.importJSON ./package/metadata.json).KPlugin;
in
stdenvNoCC.mkDerivation {
  pname = "plasma-url-shelf";
  version = metadata.Version;

  src = ./package;

  # The launcher script runs with Plasma's PATH. These are fallbacks for tools
  # missing from it; the system's own versions still come first.
  postPatch = ''
    for script in contents/code/open-window.sh contents/code/open-folder.sh contents/code/open-command.sh; do
    sed -i '1a PATH="''${PATH:+$PATH:}${
      lib.makeBinPath [
        coreutils
        gawk
        gnused
        util-linux
        xdg-utils
      ]
    }"' "$script"
    done
  '';

  dontBuild = true;
  # The script is run as "sh open-window.sh", so keep its portable shebang.
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/plasma/plasmoids/${metadata.Id}
    cp -r . $out/share/plasma/plasmoids/${metadata.Id}/
    runHook postInstall
  '';

  meta = {
    description = metadata.Description;
    platforms = lib.platforms.linux;
  };
}
