{
  description = "NixOS do vyctor: Hyprland + GNOME, tema sakura; este repo é o ~/.config";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs = { nixpkgs, ... }: {
    # sudo nixos-rebuild switch --flake ~/.config#nixos-btw --impure
    # (--impure porque o hardware vem de /etc/nixos/hardware-configuration.nix)
    nixosConfigurations.nixos-btw = nixpkgs.lib.nixosSystem {
      modules = [ ./nixos/configuration.nix ];
    };
  };
}
