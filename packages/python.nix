{ pkgs, python3 }:

let
  # Newer nixpkgs has this at the top level, older nixpkgs only in the Python set
  kde-material-you-colors =
    pkgs.kde-material-you-colors or python3.pkgs.kde-material-you-colors;
in
# Packages from End-4's sdata/uv/requirements.in
python3.withPackages (ps: with ps; [
  build pillow setuptools-scm wheel pywayland psutil kde-material-you-colors
  materialyoucolor libsass material-color-utilities setproctitle click loguru
  pycairo pygobject3 tqdm numpy opencv4 google-auth requests
])
