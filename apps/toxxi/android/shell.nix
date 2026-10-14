# The tools build-native.sh and Gradle need, on NixOS, with libclang for
# tox-sys' bindgen. rustup needs a toolchain first:
#   nix-shell --run 'rustup default stable && rustup target add aarch64-linux-android'
# `--arg c-toxcore PATH` takes a local checkout.
{
  c-toxcore ? builtins.fetchGit {
    url = "https://github.com/TokTok/c-toxcore";
    rev = "844cd6156236b66ee65f0a3ecea46502b1d31474";
    submodules = true;
  },
}:
let
  android = import ((c-toxcore.outPath or c-toxcore) + "/other/android") { };
  inherit (android) pkgs;
  home = builtins.getEnv "HOME";
in
android.shell {
  platformVersions = [ "35" "36" ];
  buildToolsVersions = [ "35.0.0" ];
  packages = with pkgs; [
    gradle pkg-config-unwrapped which file rustup
  ];
  env = {
    LIBCLANG_PATH = "${pkgs.llvmPackages.libclang.lib}/lib";
    RUSTUP_HOME = "${home}/.cache/toxxi-android/rustup";
    CARGO_HOME = "${home}/.cache/toxxi-android/cargo";
    # Keep the host assembler, linker and nm out of the NDK builds.
    shellHook = "unset AS LD NM";
  };
}
