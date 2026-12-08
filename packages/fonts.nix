{ runCommand, fetchurl }:

# End-4's UI, reading and expressive fonts (not packaged in nixpkgs)
runCommand "end4-fonts" { } ''
  mkdir -p $out/share/fonts/truetype
  cp ${fetchurl {
    name = "GoogleSansFlex.ttf";
    url = "https://raw.githubusercontent.com/end-4/google-sans-flex/251aa5abd30496368f634e54ce2a508fe5a2fdfa/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf";
    hash = "sha256-JRCot6JL6x/oFj6aSYE8z+lrVFNES5RD1CZlyk+jIMk=";
  }} $out/share/fonts/truetype/GoogleSansFlex.ttf
  cp ${fetchurl {
    name = "SpaceGrotesk.ttf";
    url = "https://raw.githubusercontent.com/google/fonts/7085eb89a950e85db5b166b7a58d414544b4140c/ofl/spacegrotesk/SpaceGrotesk%5Bwght%5D.ttf";
    hash = "sha256-rK1t4fyTQ29cDx9BN3Ue8E8a6jBj5wNlNZcP/PvXn3I=";
  }} $out/share/fonts/truetype/SpaceGrotesk.ttf
  cp ${fetchurl {
    name = "ReadexPro.ttf";
    url = "https://raw.githubusercontent.com/google/fonts/7085eb89a950e85db5b166b7a58d414544b4140c/ofl/readexpro/ReadexPro%5BHEXP,wght%5D.ttf";
    hash = "sha256-Jou6fh6POxTXmLP7DkDrqj/DkwjJrAAg4vr23xgcww4=";
  }} $out/share/fonts/truetype/ReadexPro.ttf
''
