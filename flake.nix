{
  description = "Build environment for hawkbit-ota (Buildroot)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
  let
    system = "x86_64-linux";
    pkgs = import nixpkgs { inherit system; };

    # Buildroot expects a normal Linux layout (/usr/bin and so on), so the
    # tools run inside an FHS environment.
    fhs = pkgs.buildFHSEnv {
      name = "buildroot";
      runScript = "bash";

      targetPkgs = pkgs: with pkgs; [
        gcc
        gnumake
        ncurses.dev
        pkg-config
        gnutls
        openssl
        file
        which
        unzip
        bc
        bison
        flex
        perl
        python3
        rsync
        cpio
        git
        wget
        xz
        gnutar
        gzip
        patch
        diffutils
      ] ++ pkgs.linux.nativeBuildInputs;
    };
  in {
    # Interactive shell: nix develop
    devShells.${system}.default = fhs.env;

    # Scripted build: nix run . -- ./build.sh Zaphod 1.0.0
    packages.${system}.default = fhs;
  };
}
