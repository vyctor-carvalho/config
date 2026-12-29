{
  description = "NixOS do vyctor: Hyprland + GNOME, tema sakura; este repo é o ~/.config";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs = { nixpkgs, ... }:
    let
      # Uma versão por máquina: o ambiente (home|work) escolhe o hardware
      # (nixos/hardware/<ambiente>.nix), a tela de login e o X do trabalho.
      # O `nixos/rebuild` escolhe pela ~/.config/ambiente/atual.
      sistema = ambiente: nixpkgs.lib.nixosSystem {
        specialArgs = { inherit ambiente; };
        modules = [
          ./nixos/hardware/${ambiente}.nix
          ./nixos/configuration.nix
        ];
      };
    in
    {
      # ~/.config/nixos/rebuild  (ou: sudo nixos-rebuild switch --flake ~/.config#nixos-btw)
      nixosConfigurations = {
        nixos-btw = sistema "home"; # nome da máquina: é o que o nixos-rebuild usa sem #
        nixos-btw-work = sistema "work";
      };
    };
}
