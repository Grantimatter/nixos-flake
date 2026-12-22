{
  lib,
  pkgs,
  appimageTools,
  fetchurl,
}:

let
  pname = "soundshow";
  version = "2.0.5";
  appimageName = "SoundShow-${version}-linux-x64.AppImage";

  # Upstream ships the AppImage inside a .tar.gz.
  tarball = fetchurl {
    url = "https://updates.soundshow.app/v2/stable/download/manual/${version}/linux-x64/${appimageName}.tar.gz";
    hash = "sha256-XapG2AMqxV63ChypYrpJDzW5oWk8OKCsDER7YN07Fow=";
  };

  appimage = pkgs.runCommand appimageName { } ''
    mkdir -p $out
    tar -xzf ${tarball} -C $out
  '';

  src = "${appimage}/${appimageName}";

  # Extracted AppImage, reused for the desktop icon (same derivation as the one
  # wrapType2 creates internally, so nothing is extracted twice).
  appimageContents = appimageTools.extractType2 {
    inherit pname version src;
  };
in
appimageTools.wrapType2 {
  inherit pname version src;

  # The AppImage bundles libgcrypt, which needs libgpg-error from the system.
  # It is not part of appimageTools' default FHS environment on unstable.
  extraPkgs = pkgs: [ pkgs.libgpg-error ];

  passthru = {
    inherit appimageContents;
  };

  meta = {
    description = "Soundboard for live performances";
    homepage = "https://soundshow.app";
    license = lib.licenses.unfree; # Proprietary freeware
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = pname;
  };
}
