# Patch the NVIDIA 620.85.02 open kernel modules with upstream PR #1542.
#
# The bug leaves `devMemoryTableNode` linked into `DevMemoryTable` after a
# failed insertion, so later VA-space assertions/corruption can occur. The
# patch only unlinks the node when it was actually inserted.
#
# Apply to the nvidia-open passthru used by the Zen kernel; the userspace
# driver and the kernel version stay as pinned by nixpkgs.
final: prev: {
  linuxPackages_zen = prev.linuxPackages_zen.extend (lpFinal: lpPrev: {
    nvidiaPackages = lpPrev.nvidiaPackages // {
      stable = lpPrev.nvidiaPackages.stable // {
        open = lpPrev.nvidiaPackages.stable.open.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [ ./nvidia-pr1542.patch ];
        });
      };
    };
  });
}
