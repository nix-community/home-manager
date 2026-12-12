{
  default-browser = ./copy.nix;
  default-browser-disabled = ./disabled.nix;
  default-browser-linked = ./linked.nix;
  default-browser-offer = ./offer.nix;
  default-browser-path-override = ./path-override.nix;
  default-browser-xdg-enabled = ./xdg-enabled.nix;
}
// import ./invalid.nix
