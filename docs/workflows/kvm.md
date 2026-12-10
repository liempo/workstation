# KVM monitor switching (UGreen USB Switch)

Automatic DDC/CI input switching for the shared `MSI MAG301CR2` monitor when toggling the physical UGreen USB Switch between `workstation` (macOS, DisplayPort) and `battlestation` (Windows, HDMI1).

## How it works

Both machines are stateless and watch for USB disconnect of the UGreen hub (`0x05e3:0x0610`):

- **Workstation (`home/kvm.nix`, `com.liempo.kvm`):**
  - `kvm-watch` listens to IOKit USB match/termination events (2-second debounce).
  - **On disconnect (`kvm-trigger away`):** if on AC power (`pmset`) and `MSI MAG301CR2` is connected, sends `m1ddc` VCP `0x60 = 17` (HDMI1) and runs `kvm-display mirror` so windows move to the built-in screen.
  - **On reconnect (`kvm-trigger back`):** runs `kvm-display unmirror` to restore extended display mode.
- **Battlestation (`C:\Users\Liempo\.local\bin\kvm.ps1`, Scheduled Task `KVM`):**
  - Watches WMI `__InstanceDeletionEvent` for `VID_05E3&PID_0610` (2-second debounce) and checks for `MSI MAG301CR2`.
  - **On disconnect:** sends DDC/CI VCP `0x60 = 15` (DisplayPort) via `dxva2.dll` (`SetVCPFeature`).
  - Logs to `C:\Users\Liempo\.local\state\kvm.log`.

## Monitor settings & recovery

- Enable **Input Source → Auto Scan → ON** in the MSI OSD so the monitor falls back to HDMI1 automatically when `workstation` is unplugged.
- If macOS remains mirrored after a manual switch, run `kvm-display unmirror`.
