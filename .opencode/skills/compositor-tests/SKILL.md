---
name: compositor-tests
description: Run or diagnose the repo's private compositor and GUI test harnesses (hypr-headless, gamescope-render) when a Hyprland or UI change needs real rendering.
---

The repo ships each harness plus its skip path.

- `tests/hypr-headless.sh` runs the real Hyprland config on a render node instead of stubs, with software rendering (`LIBGL_ALWAYS_SOFTWARE=1`), a private `XDG_RUNTIME_DIR`, `AQ_NO_KMS_REQUIREMENT=1`, and `env -i`. It skips green when no render node exists, and when the node's driver is `nvidia`: the proprietary driver has no software-rendering path for a second private compositor (`CBackend::create()` fails with and without `LIBGL_ALWAYS_SOFTWARE`), see task 162.
- `tests/gamescope-render.sh` is the stubs-free GUI-client test: gamescope's headless backend needs no render node and no GPU (`vulkan-swrast` supplies the CPU Vulkan device). It needs gamescope, `vulkan-swrast`, a writable `/dev/udmabuf` (lavapipe dma-buf), and the mesa EGL vendor file; it skips green when any is missing. It starts gamescope on a private `XDG_RUNTIME_DIR` with `-R` pointing at a pre-created file, stages the repo rofi and waybar configs with palette stubs (the matugen output is not in the repo), and pins `__EGL_VENDOR_LIBRARY_FILENAMES` to the mesa vendor, or Xwayland crashes through libEGL_nvidia and takes gamescope down on SIGTERM. waybar is attempted: gamescope 3.17 advertises no `zxdg_output_manager_v1`, which waybar 0.16 requires. The known gap is recorded; any other exit fails.
- Other headless compositors are out of scope; `AQ_BACKENDS` is Qt-only.
