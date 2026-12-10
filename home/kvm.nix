{pkgs, ...}: let
  # UGreen USB Switch / monitor USB hub (GenesysLogic USB2.1 Hub).
  usbVendorId = "0x05e3"; # 1507
  usbProductId = "0x0610"; # 1552
  monitorName = "MSI MAG301CR2";
  monitorVendor = "13929"; # 0x3669
  monitorModel = "15540"; # 0x3cb4
  targetInput = "17"; # HDMI1 (battlestation)

  # Mirror the external monitor onto the built-in display (public CoreGraphics API).
  # Mirroring keeps windows on the MacBook screen while the monitor shows battlestation.
  kvmDisplay = pkgs.stdenv.mkDerivation {
    name = "kvm-display";
    dontUnpack = true;
    buildPhase = ''
      cat > display.c << 'EOF'
      #include <CoreGraphics/CoreGraphics.h>
      #include <stdio.h>
      #include <string.h>

      static const uint32_t kMonitorVendor = ${monitorVendor};
      static const uint32_t kMonitorModel = ${monitorModel};

      static int find_displays(CGDirectDisplayID *external, CGDirectDisplayID *builtin) {
        CGDirectDisplayID ids[16];
        uint32_t count = 0;
        *external = kCGNullDirectDisplay;
        *builtin = kCGNullDirectDisplay;
        if (CGGetOnlineDisplayList(16, ids, &count) != kCGErrorSuccess) return 0;
        for (uint32_t i = 0; i < count; i++) {
          if (CGDisplayIsBuiltin(ids[i])) {
            *builtin = ids[i];
          } else if (CGDisplayVendorNumber(ids[i]) == kMonitorVendor &&
                     CGDisplayModelNumber(ids[i]) == kMonitorModel) {
            *external = ids[i];
          }
        }
        return *external != kCGNullDirectDisplay && *builtin != kCGNullDirectDisplay;
      }

      int main(int argc, char **argv) {
        if (argc < 2 || (strcmp(argv[1], "mirror") && strcmp(argv[1], "unmirror"))) {
          fprintf(stderr, "usage: kvm-display mirror|unmirror\n");
          return 2;
        }
        CGDirectDisplayID ext, builtin;
        if (!find_displays(&ext, &builtin)) {
          fprintf(stderr, "kvm-display: external monitor or built-in display not found\n");
          return 1;
        }
        CGDisplayConfigRef cfg;
        if (CGBeginDisplayConfiguration(&cfg) != kCGErrorSuccess) return 1;
        CGDirectDisplayID master = strcmp(argv[1], "mirror") == 0 ? builtin : kCGNullDirectDisplay;
        if (CGConfigureDisplayMirrorOfDisplay(cfg, ext, master) != kCGErrorSuccess) {
          CGCancelDisplayConfiguration(cfg);
          return 1;
        }
        if (CGCompleteDisplayConfiguration(cfg, kCGConfigureForSession) != kCGErrorSuccess) return 1;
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
  #   away: switch monitor to battlestation (HDMI1) and mirror the display off the workstation.
  #   back: unmirror so the monitor is extended again.
  kvmTrigger = pkgs.writeShellApplication {
    name = "kvm-trigger";
    runtimeInputs = [pkgs.m1ddc pkgs.gnugrep pkgs.gnused];
    text = ''
      mode=''${1:-away}

      if [[ "$mode" == back ]]; then
        ${kvmDisplay}/bin/kvm-display unmirror >/dev/null 2>&1 || true
        exit 0
      fi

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
      ${kvmDisplay}/bin/kvm-display mirror >/dev/null 2>&1 || true
    '';
  };

  kvmWatch = pkgs.stdenv.mkDerivation {
    name = "kvm-watch";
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

      // Hub disconnected (UGreen switched away from workstation) -> hand off to battlestation.
      static void on_device_removed(void *refCon, io_iterator_t iterator) {
        (void)refCon;
        if (!drain(iterator)) return;

        time_t now = time(NULL);
        if (now - last_removed < 2) return;
        last_removed = now;
        run_trigger("away");
      }

      // Hub reconnected (UGreen switched back to workstation) -> restore the display.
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
          fprintf(stderr, "kvm-watch: failed to create IOKit notification port\n");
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
          fprintf(stderr, "kvm-watch: failed to register removal notification (0x%x)\n", kr);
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
          fprintf(stderr, "kvm-watch: failed to register add notification (0x%x)\n", kr);
          return 1;
        }

        // Drain initial iterators to arm the notifications without firing.
        drain(removed_iter);
        drain(added_iter);

        CFRunLoopRun();
        return 0;
      }
      EOF
      $CC -O2 -Wall -Wextra watch.c -framework IOKit -framework CoreFoundation -o kvm-watch
    '';
    installPhase = ''
      mkdir -p "$out/bin"
      cp kvm-watch "$out/bin/kvm-watch"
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
      ProgramArguments = ["${kvmWatch}/bin/kvm-watch"];
      RunAtLoad = true;
      KeepAlive = true;
      LimitLoadToSessionType = "Aqua";
    };
  };
}
