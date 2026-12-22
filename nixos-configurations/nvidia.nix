{ config, lib, modulesPath, pkgs, ... }:
{
  imports = [ 
    (modulesPath + "/installer/scan/not-detected.nix")
  ];
  
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  environment.systemPackages = with pkgs; [
    nvidia-container-toolkit
  ];

  services.xserver.videoDrivers = [ "nvidia" "fbdev"];

  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = false;
    powerManagement.finegrained = false;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;

    # Pin to 595.99.02: 595.71.05 (still the 26.05 stable default) fails to build
    # open kernel modules on kernel 7.2 with GCC 15 - missing `#include <string.h>`
    # for strncpy() in kernel-open/nvidia/os-interface.c (nixpkgs issue #554125).
    # 595.99.02 uses strscpy() instead and builds cleanly.
    # package =
      # config.boot.kernelPackages.nvidiaPackages.mkDriver {
      #   version = "595.99.02";
      #   sha256_64bit = "sha256-6HR3lYv3YwcFSTJL1a1slI66btIQ5EAFs+/4SUD24ew=";
      #   sha256_aarch64 = "sha256-CCqHZTN2KNOZ4yZp2rDcuRJp9pHfRw47k4m4dWnS/2w=";
      #   openSha256 = "sha256-T36x/jx8yQ8l3LFp1rZIrTfcSwbGy8YSAvXOUSptpb4=";
      #   settingsSha256 = "sha256-GYCcnxfKPrTCrsmd25sMyzfC5cqJQJx0c31haooyTYM=";
      #   persistencedSha256 = "sha256-VyKtF/HdHPQrHHK6opSO69M72LmnGZtauuchj9uuje8=";
      # };
  };

  # hardware.nvidia-container-toolkit.enable = true;

  # despite deprecation warning, `hardware.nvidia-container-toolkit.enable`
  # does NOT register the nvidia docker runtime (only enables CDI).
  # virtualisation.docker.enableNvidia = true;

  nixpkgs.config.cudaSupport = true;
}
