#!/system/bin/sh
# Shade144: patch this device's own magellan_core.jar at boot.
# Root managers run post-fs-data.sh before they mount module files, so the
# stock jar is visible here. The patched jar is kept until the stock jar
# changes (firmware update), then it is rebuilt from the new one.

MODDIR=${0%/*}
[ -f "$MODDIR/module.prop" ] || exit 0

STOCK=/system_ext/framework/magellan_core.jar
OUT_DIR=$MODDIR/system/system_ext/framework
OUT=$OUT_DIR/magellan_core.jar
LOG=$MODDIR/patch.log
BUILD=$(getprop ro.build.fingerprint)

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"; }
md5() { md5sum "$1" 2>/dev/null | cut -d' ' -f1; }
drop() { rm -rf "$MODDIR/system"; }

if [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 65536 ]; then
  : > "$LOG"
fi

if [ ! -f "$STOCK" ]; then
  drop
  log "$STOCK not found, nothing to patch"
  exit 0
fi

stock=$(md5 "$STOCK")
if [ -f "$OUT" ]; then
  if [ "$stock" = "$(md5 "$OUT")" ]; then
    # Our jar is already mounted (this manager mounts before running scripts).
    [ "$BUILD" = "$(cat "$MODDIR/patched.build" 2>/dev/null)" ] && exit 0
    drop
    log "firmware changed while the patched jar was mounted, removed it; the next boot patches the new stock jar"
    exit 0
  fi
  [ "$stock" = "$(cat "$MODDIR/patched.stock" 2>/dev/null)" ] && exit 0
fi

drop
mkdir -p "$OUT_DIR"
log "patching $STOCK (md5 $stock, $BUILD)"
if "$MODDIR/bin/patcher" patch --prefix shade144 --default-fps 144 "$STOCK" "$OUT.new" >> "$LOG" 2>&1; then
  chmod 644 "$OUT.new"
  chcon u:object_r:system_file:s0 "$OUT.new" 2>/dev/null
  mv -f "$OUT.new" "$OUT"
  echo "$stock" > "$MODDIR/patched.stock"
  echo "$BUILD" > "$MODDIR/patched.build"
  log "done, patched jar md5 $(md5 "$OUT")"
else
  drop
  log "patch failed, the stock refresh policy stays"
fi
