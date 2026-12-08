{ quickshell, kdePackages }:

quickshell.withModules (with kdePackages; [
  qt5compat qtpositioning qtlocation qtmultimedia qtsensors qtsvg qtimageformats
  qtquicktimeline qtvirtualkeyboard qttools qttranslations qtwayland
  kirigami syntax-highlighting
])
