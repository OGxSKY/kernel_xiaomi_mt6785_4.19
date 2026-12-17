### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers

### AnyKernel setup
# global properties
properties() { '
kernel.string=Spark 4.19 BakaSU-SUSFS by @OGxSKY for Redmi Note 8 Pro (begonia) | KernelSU Version: __KSU_VERSION__
do.devicecheck=1
do.modules=0
do.systemless=1
do.cleanup=1
do.cleanuponabort=1
device.name1=begonia
device.name2=begoniain
device.name3=
device.name4=
device.name5=
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties


### AnyKernel install
## boot files attributes
boot_attributes() {
set_perm_recursive 0 0 755 644 $RAMDISK/*;
set_perm_recursive 0 0 750 750 $RAMDISK/init* $RAMDISK/sbin;
} # end attributes

isTimRom() {
  local build_prop="/system/build.prop"
  [ -f "$build_prop" ] || build_prop="/system_root/system/build.prop"

  if [ -f "$build_prop" ] && grep -qE "ro\.crdroid\.build\.version|ro\.evolution" "$build_prop" && grep -qi "timjosten" "$build_prop"; then
    return 0
  fi
  return 1
}

# boot shell variables
BLOCK=/dev/block/platform/bootdevice/by-name/boot;
IS_SLOT_DEVICE=0;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

if isTimRom; then
  BLOCK=boot;
  RAMDISK_COMPRESSION=none;

  # import functions/variables and setup patching - see for reference (DO NOT REMOVE)
  . tools/ak3-core.sh;

  ui_print " » Custom ROM recognition: Timjosten signature detected";
  ui_print " » Applying vibration/zram initcall_blacklist fix";
  ui_print " » Flashing Spark 4.19 BakaSU-SUSFS...";

  split_boot;
  patch_cmdline initcall_blacklist initcall_blacklist=;
  flash_boot;
else
  # import functions/variables and setup patching - see for reference (DO NOT REMOVE)
  . tools/ak3-core.sh;

  rm -rf $RAMDISK/overlay $RAMDISK/overlay.d;

  ui_print " » Flashing Spark 4.19 BakaSU-SUSFS...";

  dump_boot;
  write_boot;
fi
