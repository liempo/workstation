# KVM monitor switching

Automatic DDC/CI input switching for the shared `MSI MAG301CR2` monitor when toggling the physical USB switch between `workstation` (macOS, DisplayPort) and `battlestation` (Windows, HDMI1).

## How it works

Both machines are stateless and watch for USB disconnect of the switch hub (`0x05e3:0x0610`):

- **Workstation (`home/kvm.nix`, `com.liempo.kvm`):**
  - `kvm` listens to IOKit USB match/termination events (2-second debounce).
  - **On disconnect (`kvm-trigger away`):** after a 0.5s settle delay (to ignore full dock/cable unplugs), if on AC power (`pmset`) and `MSI MAG301CR2` is connected, sends `m1ddc` VCP `0x60 = 17` (HDMI1), runs `kvm-display disable` (via SkyLight `CGSConfigureDisplayEnabled`) so macOS disconnects the external display and moves windows to the built-in screen, and starts a background DDC poll (every 2s while disabled) that runs `kvm-display enable` automatically if `m1ddc get input` returns `110` (manual OSD / Auto Scan switch back to DisplayPort).
  - **On reconnect (`kvm-trigger back`):** stops the OSD poll and retries `kvm-display enable` for up to 10s (every 0.5s) until `MSI MAG301CR2` is re-enabled.
- **Battlestation (`C:\Users\Liempo\.local\bin\kvm.ps1`, Scheduled Task `KVM`):**
  - Watches WMI `__InstanceDeletionEvent` for `VID_05E3&PID_0610` (2-second debounce) and checks for `MSI MAG301CR2`.
  - **On disconnect:** sends DDC/CI VCP `0x60 = 15` (DisplayPort) via `dxva2.dll` (`SetVCPFeature`).
  - Logs to `C:\Users\Liempo\.local\state\kvm.log`.

## Monitor settings & recovery

- Enable **Input Source → Auto Scan → ON** in the MSI OSD so the monitor falls back to HDMI1 automatically when `workstation` is unplugged.
- If macOS ever leaves the monitor disabled, run `kvm-display enable`.
