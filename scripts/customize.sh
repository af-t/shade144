#!/system/bin/sh
# Shade144 installer, sourced by the root manager after unzip.
# Checks the device, then dry-runs the patcher on the current jar so an
# unsupported firmware is reported before the reboot.
# NOTE: do NOT use `exit` here, use `abort` on fatal errors.

[ -n "${MODPATH:-}" ] || abort "! MODPATH not set"
[ "${ARCH:-}" = "arm64" ] || abort "! Shade144 needs an arm64 device (ARCH=${ARCH:-unknown})"
[ "${API:-0}" -ge 35 ] || abort "! Shade144 needs Android 15 or newer (API ${API:-unknown})"

JAR=/system_ext/framework/magellan_core.jar
[ -f "$JAR" ] || abort "! $JAR not found, this is not a Transsion OS firmware"

set_perm "$MODPATH/bin/patcher" 0 0 0755
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
rm -f /data/local/tmp/shade144_action.log

ui_print "- Checking $JAR"
CHECK="${TMPDIR:-/dev/tmp}/shade144_check.jar"
if RESULT=$("$MODPATH/bin/patcher" patch --prefix shade144 --default-fps 144 "$JAR" "$CHECK" 2>&1); then
  ui_print "- Supported, the jar is patched at boot"
else
  case "$RESULT" in
    *"already patched"*)
      ui_print "- The running jar is already patched, fine"
      ;;
    *)
      ui_print "! This firmware's jar cannot be patched:"
      ui_print "! $RESULT"
      ui_print "! The module will keep the stock refresh policy"
      ;;
  esac
fi
rm -f "$CHECK"

ui_print "- Reboot to apply"
