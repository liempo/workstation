{pkgs, ...}: let
  # USB switch hub (GenesysLogic USB2.1 Hub).
  usbVendorId = "0x05e3"; # 1507
  usbProductId = "0x0610"; # 1552
  monitorName = "MSI MAG301CR2";
  monitorVendor = "13929"; # 0x3669
  monitorModel = "15540"; # 0x3cb4
  targetInput = "17"; # HDMI1 (battlestation)
  workstationInputReadback = "110"; # m1ddc `get input` value when MSI is on DisplayPort

  # Disable/enable the external monitor in macOS without unplugging it (SkyLight CGSConfigureDisplayEnabled).
  # Disabling moves windows cleanly to the built-in screen while the monitor shows battlestation.
  kvmDisplay = pkgs.stdenv.mkDerivation {
    name = "kvm-display";
    dontUnpack = true;
    buildPhase = ''
      cat > display.c << 'EOF'
      #include <CoreGraphics/CoreGraphics.h>
      #include <dlfcn.h>
      #include <stdbool.h>
      #include <stdio.h>
      #include <stdlib.h>
      #include <string.h>

      typedef CGError (*CGSConfigureDisplayEnabledFn)(CGDisplayConfigRef, CGDirectDisplayID, bool);

      static const uint32_t kMonitorVendor = ${monitorVendor};
      static const uint32_t kMonitorModel = ${monitorModel};
      static const char *kIdFile = "/tmp/kvm-display-id";

      static CGDirectDisplayID find_external(void) {
        CGDirectDisplayID ids[16];
        uint32_t count = 0;
        if (CGGetOnlineDisplayList(16, ids, &count) == kCGErrorSuccess) {
          for (uint32_t i = 0; i < count; i++) {
            if (!CGDisplayIsBuiltin(ids[i]) &&
                CGDisplayVendorNumber(ids[i]) == kMonitorVendor &&
                CGDisplayModelNumber(ids[i]) == kMonitorModel) {
              return ids[i];
            }
          }
        }
        // Fallback: read last saved display ID (in case disabled display is omitted from online list).
        FILE *f = fopen(kIdFile, "r");
        if (f) {
          unsigned id = 0;
          int ok = fscanf(f, "%u", &id) == 1;
          fclose(f);
          if (ok && id != 0) return (CGDirectDisplayID)id;
        }
        return kCGNullDirectDisplay;
      }

      static void save_id(CGDirectDisplayID id) {
        FILE *f = fopen(kIdFile, "w");
        if (f) {
          fprintf(f, "%u\n", (unsigned)id);
          fclose(f);
        }
      }

      static CGSConfigureDisplayEnabledFn load_cgs_fn(void) {
        void *sl = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY);
        CGSConfigureDisplayEnabledFn fn = (CGSConfigureDisplayEnabledFn)dlsym(RTLD_DEFAULT, "CGSConfigureDisplayEnabled");
        if (!fn && sl) fn = (CGSConfigureDisplayEnabledFn)dlsym(sl, "CGSConfigureDisplayEnabled");
        return fn;
      }

      int main(int argc, char **argv) {
        if (argc < 2 || (strcmp(argv[1], "disable") && strcmp(argv[1], "enable") && strcmp(argv[1], "is-disabled"))) {
          fprintf(stderr, "usage: kvm-display disable|enable|is-disabled\n");
          return 2;
        }
        CGDirectDisplayID ext = find_external();
        if (ext == kCGNullDirectDisplay) {
          fprintf(stderr, "kvm-display: external monitor not found\n");
          return 1;
        }
        if (strcmp(argv[1], "is-disabled") == 0) {
          return CGDisplayIsActive(ext) ? 1 : 0;
        }
        CGSConfigureDisplayEnabledFn fn = load_cgs_fn();
        if (!fn) {
          fprintf(stderr, "kvm-display: CGSConfigureDisplayEnabled unavailable\n");
          return 1;
        }
        bool enable = strcmp(argv[1], "enable") == 0;
        if (!enable) save_id(ext);
        CGDisplayConfigRef cfg;
        if (CGBeginDisplayConfiguration(&cfg) != kCGErrorSuccess) return 1;
        if (fn(cfg, ext, enable) != kCGErrorSuccess) {
          CGCancelDisplayConfiguration(cfg);
          return 1;
        }
        if (CGCompleteDisplayConfiguration(cfg, kCGConfigureForSession) != kCGErrorSuccess) return 1;
        if (enable) remove(kIdFile);
        return 0;
      }
      EOF
      $CC -O2 -Wall -Wextra display.c -framework CoreGraphics -o kvm-display
    '';
    installPhase = ''
      mkdir -p "$out/bin"
      cp kvm-display "$out/bin/kvm-display"
    '';
  };

  # Usage: kvm-trigger [away|back]
  #   away: switch monitor to battlestation (HDMI1), disable external display in macOS,
  #         and watch DDC input so switching back via OSD also re-enables it automatically.
  #   back: stop any OSD watcher and re-enable the external display.
  kvmTrigger = pkgs.writeShellApplication {
    name = "kvm-trigger";
    runtimeInputs = [pkgs.m1ddc pkgs.gnugrep pkgs.gnused];
    text = ''
      mode=''${1:-away}
      pidfile="/tmp/kvm-osd-watch.pid"

      stop_osd_watch() {
        if [[ -f "$pidfile" ]]; then
          kill "$(cat "$pidfile")" 2>/dev/null || true
          rm -f "$pidfile"
        fi
      }

      if [[ "$mode" == back ]]; then
        stop_osd_watch
        # Wait for the external monitor to finish DisplayPort handshake after replug.
        for _ in $(seq 1 20); do
          if ${kvmDisplay}/bin/kvm-display enable >/dev/null 2>&1; then
            exit 0
          fi
          sleep 0.5
        done
        exit 0
      fi

      # Brief settle delay so a full dock/cable unplug drops AC/DP before guards run.
      sleep 0.5

      # Guard 1: workstation must be on AC power (charging / plugged in).
      if ! /usr/bin/pmset -g batt | grep -q "AC Power"; then
        exit 0
      fi

      # Guard 2: external monitor must be connected.
      display_id=$(m1ddc display list | grep -F "${monitorName}" | sed -n 's/^\[\([0-9]*\)\].*/\1/p' | head -n 1)
      if [[ -z "$display_id" ]]; then
        exit 0
      fi

      m1ddc display "$display_id" set input "${targetInput}" >/dev/null
      ${kvmDisplay}/bin/kvm-display disable >/dev/null 2>&1 || true

      # Watch for manual OSD / Auto Scan switch back to DisplayPort while disabled.
      stop_osd_watch
      (
        sleep 2
        while ${kvmDisplay}/bin/kvm-display is-disabled >/dev/null 2>&1; do
          cur=$(m1ddc display "$display_id" get input 2>/dev/null || true)
          if [[ "$cur" == "${workstationInputReadback}" ]]; then
            ${kvmDisplay}/bin/kvm-display enable >/dev/null 2>&1 || true
            break
          fi
          sleep 2
        done
        rm -f "$pidfile"
      ) </dev/null >/dev/null 2>&1 &
      echo $! > "$pidfile"
    '';
  };

  kvmWatch = pkgs.stdenv.mkDerivation {
    name = "kvm";
    dontUnpack = true;
    buildPhase = ''
      cat > watch.c << 'EOF'
      #include <CoreFoundation/CoreFoundation.h>
      #include <IOKit/IOKitLib.h>
      #include <IOKit/usb/IOUSBLib.h>
      #include <signal.h>
      #include <stdio.h>
      #include <time.h>
      #include <unistd.h>

      static const int kVendorId = ${usbVendorId};
      static const int kProductId = ${usbProductId};
      static const char *kTriggerBin = "${kvmTrigger}/bin/kvm-trigger";
      static time_t last_removed = 0;
      static time_t last_added = 0;

      static void run_trigger(const char *mode) {
        pid_t pid = fork();
        if (pid == 0) {
          char *const argv[] = { (char *)kTriggerBin, (char *)mode, NULL };
          execv(kTriggerBin, argv);
          _exit(127);
        }
      }

      static int drain(io_iterator_t iterator) {
        int seen = 0;
        io_service_t obj;
        while ((obj = IOIteratorNext(iterator)) != 0) {
          IOObjectRelease(obj);
          seen = 1;
        }
        return seen;
      }

      // Hub disconnected (USB switched away from workstation) -> hand off to battlestation.
      static void on_device_removed(void *refCon, io_iterator_t iterator) {
        (void)refCon;
        if (!drain(iterator)) return;

        time_t now = time(NULL);
        if (now - last_removed < 2) return;
        last_removed = now;
        run_trigger("away");
      }

      // Hub reconnected (USB switched back to workstation) -> restore the display.
      static void on_device_added(void *refCon, io_iterator_t iterator) {
        (void)refCon;
        if (!drain(iterator)) return;

        time_t now = time(NULL);
        if (now - last_added < 2) return;
        last_added = now;
        run_trigger("back");
      }

      static CFMutableDictionaryRef make_matching(void) {
        CFMutableDictionaryRef matching = IOServiceMatching("IOUSBHostDevice");
        CFNumberRef vid = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &kVendorId);
        CFNumberRef pid = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &kProductId);
        CFDictionarySetValue(matching, CFSTR(kUSBVendorID), vid);
        CFDictionarySetValue(matching, CFSTR(kUSBProductID), pid);
        CFRelease(vid);
        CFRelease(pid);
        return matching;
      }

      int main(void) {
        signal(SIGCHLD, SIG_IGN);

        IONotificationPortRef notify_port = IONotificationPortCreate(kIOMainPortDefault);
        if (!notify_port) {
          fprintf(stderr, "kvm: failed to create IOKit notification port\n");
          return 1;
        }

        CFRunLoopAddSource(
          CFRunLoopGetCurrent(),
          IONotificationPortGetRunLoopSource(notify_port),
          kCFRunLoopDefaultMode
        );

        io_iterator_t removed_iter = 0;
        kern_return_t kr = IOServiceAddMatchingNotification(
          notify_port,
          kIOTerminatedNotification,
          make_matching(),
          on_device_removed,
          NULL,
          &removed_iter
        );
        if (kr != KERN_SUCCESS) {
          fprintf(stderr, "kvm: failed to register removal notification (0x%x)\n", kr);
          return 1;
        }

        io_iterator_t added_iter = 0;
        kr = IOServiceAddMatchingNotification(
          notify_port,
          kIOFirstMatchNotification,
          make_matching(),
          on_device_added,
          NULL,
          &added_iter
        );
        if (kr != KERN_SUCCESS) {
          fprintf(stderr, "kvm: failed to register add notification (0x%x)\n", kr);
          return 1;
        }

        // Drain initial iterators to arm the notifications without firing.
        drain(removed_iter);
        drain(added_iter);

        CFRunLoopRun();
        return 0;
      }
      EOF
      $CC -O2 -Wall -Wextra watch.c -framework IOKit -framework CoreFoundation -o kvm
    '';
    installPhase = ''
      mkdir -p "$out/bin"
      cp kvm "$out/bin/kvm"
    '';
  };
in {
  home.packages = [
    pkgs.m1ddc
    kvmDisplay
    kvmTrigger
    kvmWatch
  ];

  launchd.agents.kvm = {
    enable = true;
    waitForNixStore = false;
    config = {
      Label = "com.liempo.kvm";
      ProgramArguments = ["${kvmWatch}/bin/kvm"];
      RunAtLoad = true;
      KeepAlive = true;
      LimitLoadToSessionType = "Aqua";
    };
  };
}
