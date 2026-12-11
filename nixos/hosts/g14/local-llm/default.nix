{
  config,
  lib,
  pkgs,
  ...
}:
let
  spec = import ./models.nix { inherit lib pkgs; };

  llamaCppCuda =
    (import pkgs.path {
      system = pkgs.stdenv.hostPlatform.system;
      config = {
        allowUnfree = true;
        cudaSupport = true;
        cudaCapabilities = [ "12.0" ];
      };
    }).llama-cpp;

  tools = import ./tools.nix {
    inherit
      lib
      pkgs
      spec
      llamaCppCuda
      ;
  };

  servicesConfig = import ./services.nix {
    inherit
      config
      lib
      pkgs
      spec
      llamaCppCuda
      ;
  };
in
servicesConfig
// {
  environment.systemPackages = lib.attrValues tools;
}
