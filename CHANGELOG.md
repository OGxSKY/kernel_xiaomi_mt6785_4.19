# Spark 4.19 BakaSU-SUSFS Changelog

Based on `Saikrishna1504/kernel_xiaomi_mt6785_4.19` (`lineage-23.2`, Linux `4.19.325-cip137-st21`), matching the feature set of `PoWeR v4.19.325` with **BakaSU + SUSFS v2.4.0** instead of KernelSU-Next.

## 1. Root & SUSFS Integration
- **BakaSU (`Baka-SU/BakaSU`)**: Imported as the `KernelSU` submodule (commit `963810b7a14406599ced98b8d64107921b01a951`) and linked at `drivers/kernelsu -> ../KernelSU/kernel`, hooked in `drivers/Makefile` and `drivers/Kconfig`.
- **Previous Manual Hook Cleanup**: Reverted the prior `CONFIG_KSU_MANUAL_HOOK` edits in `drivers/input/input.c`, `fs/exec.c`, `fs/open.c`, `fs/read_write.c`, `fs/stat.c`, `kernel/reboot.c`, and `kernel/sys.c` so `BakaSU` SUSFS inline mode (`CONFIG_KSU_SUSFS=y`) complies with `KernelSU/kernel/tools/inline_hook_check.mk`.
- **SUSFS v2.4.0 Backport (`simonpunk/susfs4ksu`, `gki-android12-5.10` branch)**:
  - Imported `fs/susfs.c`, `include/linux/susfs.h`, and `include/linux/susfs_def.h` (added `<linux/cred.h>` and `<linux/thread_info.h>` to `susfs_def.h` for 4.19 `current_uid()` and thread flag helpers).
  - Applied `50_add_susfs_in_gki-android12-5.10.patch` and resolved all Linux 4.19 rejects by hand:
    - `fs/Makefile`: added `obj-$(CONFIG_KSU_SUSFS) += susfs.o`.
    - `fs/exec.c`: adapted SUSFS `ksu_handle_execveat`, `ksu_handle_execveat_sucompat`, `ksu_handle_post_execveat_sucompat`, and preinit hooks (`ksu_setup_preinit_file`, `ksu_preinit_handle_post_execveat`) to 4.19's `__do_execve_file(..., struct file *file)` layout and resource-cleanup error path.
    - `fs/open.c`: adapted `do_faccessat(dfd, filename, mode)` (3-arg 4.19 signature) with `getname_flags`/`filename_lookup` and `ksu_handle_faccessat`.
    - `fs/stat.c`: adapted `vfs_getattr_nosec`, `vfs_statx_fd` (`ksu_handle_vfs_fstat`), and `vfs_statx` (`ksu_handle_stat`) for 4.19's `struct kstat` (which has no `mnt_id` field).
    - `fs/statfs.c`: added `statfs_by_dentry_wrapper`, `calculate_f_flags_wrapper`, and `susfs_statfs_by_dentry`.
    - `fs/super.c`, `fs/notify/fdinfo.c`, `mm/memory.c`: resolved header and `__access_remote_vm` (`tsk, mm, ...`) context offsets.
    - `fs/proc/cmdline.c` (replaces 5.10's `fs/proc/bootconfig.c`): wired `susfs_spoof_cmdline_or_bootconfig` into `cmdline_proc_show` alongside `CONFIG_PROC_BEGONIA_CMDLINE`.
    - `fs/proc/base.c`: added `SUSFS_IS_INODE_SUS_MAP` filtering in both VMA passes of `proc_map_files_readdir`.
    - `fs/proc/fd.c`: adapted `seq_show` SUS_KSTAT / SUS_MOUNT spoofing to 4.19's `pos`/`flags`/`mnt_id` output format.
    - `fs/proc/task_mmu.c`: adapted `show_map_vma` (`VMA_PAD_START(vma)` -> `vma->vm_end`), `show_smap`, `show_smaps_rollup`, and `pagemap_read` SUS_MAP/OPEN_REDIRECT checks to 4.19's 2-argument `smap_gather_stats`.
    - `fs/namei.c`: added `nameidata.state`, `lookup_fast`, `__lookup_slow`, `walk_component`, `link_path_walk`, `lookup_last`, `lookup_open`, `do_last` (4.19 equivalent of `open_last_lookups`), and `path_openat` `OPEN_REDIRECT` handling (re-allocating `struct file` safely after `do_last` opens the initial path).
    - `fs/namespace.c`: adapted `susfs_alloc_unshare_ksu_vfsmnt` and `susfs_alloc_non_unshare_ksu_vfsmnt` to 4.19's `struct mount` (`mnt.data = NULL`, `init_fs_pin(&mnt->mnt_umount, drop_mountpoint)`, no `mnt_stuck_children`), plus `vfs_create_mount`, `clone_mnt`, and `copy_mnt_ns`.
    - `fs/readdir.c`: adapted `fillonedir`, `filldir`, `filldir64`, `compat_fillonedir`, and `compat_filldir` SUS_PATH filtering to 4.19's `access_ok` layout.
    - `kernel/sys.c`: placed `(void)ksu_handle_setresuid(ruid, euid, suid)` in `__sys_setresuid`.
    - `scripts/kallsyms.c`: integrated `ksu_susfs_symbol_hide` / `ksu_susfs_prefixes` into 4.19's `symbol_valid()`.
    - `security/selinux/avc.c`: integrated `susfs_is_avc_log_spoofing_enabled` into 4.19's `avc_dump_query` (with `kfree(scontext)`).
    - `security/selinux/ss/status.c` (replaces 5.10's `security/selinux/status.c`): updated `selinux_status_update_setenforce` and `selinux_status_update_policyload` using `state->ss->status_lock`.
    - `security/selinux/ss/services.c`: ported `susfs_string_to_context_struct`, `susfs_security_context_to_sid_core`, and `susfs_security_compute_av_user` from 5.10 RCU `state->policy` / `symtab_search` to 4.19 `state->ss->policy_rwlock` / `hashtab_search`, and gated `state->ss->latest_granting` updates in `security_load_policy` and `security_set_bools`.
    - `fs/susfs.c`: adapted `fsnotify_ops` from 5.9+ `.handle_inode_event` to 4.19 `.handle_event`.

## 2. Differences from PoWeR KSUN Build (BakaSU vs. KernelSU-Next ABI/Kconfig)
- **`CONFIG_KSU_SUSFS` vs `CONFIG_KSU_MANUAL_HOOK`:** In BakaSU (`kernel/Kconfig`), `KSU_TRACEPOINT_HOOK`, `KSU_MANUAL_HOOK`, and `KSU_SUSFS` are mutually exclusive options in a single `choice` block. Enabling `CONFIG_KSU_SUSFS=y` selects BakaSU's SUSFS inline-hook mode and leaves `CONFIG_KSU_MANUAL_HOOK` unset.
- **Supercall / SUSFS ABI:** BakaSU targets SUSFS v2.x (`SUSFS_MAGIC` `0xFAFAFAFA` dispatched through `sys_reboot` -> `ksu_handle_susfs_cmd`), whereas SUSFS v1.5.x on KernelSU-Next uses `prctl`-based hooks. Backporting SUSFS v2.4.0 aligns the kernel side with BakaSU's `supercall/dispatch.c` and `selinux_hide_susfs.c`.
- **Removed / Unavailable Kconfig Options:**
  - `CONFIG_KSU_SUSFS_TRY_UMOUNT`: not present in BakaSU / SUSFS v2.4.0 (replaced by BakaSU's `KSU_IOCTL_MANAGE_TRY_UMOUNT` / `feature/kernel_umount.c` and SUSFS v2.4.0 mount hiding).
  - `CONFIG_KSU_SUSFS_SUS_MEMFD`: not present in BakaSU or upstream `simonpunk/susfs4ksu`.
  - Added BakaSU/SUSFS v2.4.0 option: `CONFIG_KSU_SUSFS_PRIORITY_UID_FILTER=y`.

## 3. Config, Branding & Packaging
- Added `arch/arm64/configs/spark.config` merged on top of `k85v1_64_k419_defconfig` and `vendor/begonia.config`, setting `CONFIG_LOCALVERSION="-Spark-BakaSu-Susfs-NM-DS"` (removed `localversion-cip` and `localversion-st` -> `4.19.325-Spark-BakaSu-Susfs-NM-DS`, built as `OGxSKY@Spark`) and all PoWeR scheduler, memory, crypto, networking, WireGuard, IP_SET, F2FS, exFAT, EROFS, OverlayFS, and IKCONFIG options.
- Added `anykernel/anykernel.sh` (based on `osm0sis/AnyKernel3` with `PATCH_VBMETA_FLAG=auto`, `IS_SLOT_DEVICE=0`, `RAMDISK_COMPRESSION=auto`, `BLOCK=/dev/block/platform/bootdevice/by-name/boot`, and Timjosten crDroid/Evolution `initcall_blacklist` handling) and `anykernel/CREDITS`.
- Added `.github/workflows/build-spark.yml` using TheRagingBeast TRB Clang 18 (`voltageos/clang` `b0fa406b`) + LLD (`LLVM=1 LLVM_IAS=1`) and `aarch64-linux-gnu-` / `arm-linux-gnueabi-`, packaging `Image.gz-dtb` (which already appends `mt6785.dtb` + `begonia.dtbo`) into AnyKernel3 without a separate `dtb` entry and verifying Image strings, extracted `ikconfig`, and AnyKernel3 branding.

## 4. NoMount & DroidSpaces Integration
- **NoMount (`maxsteeel/nomount`, `v2.4.0`)**: Added as the `NoMount` submodule, linked at `fs/nomount -> ../NoMount/kernel/src`, hooked in `fs/Makefile` and `fs/Kconfig`, and enabled via `CONFIG_NOMOUNT=y`.
- **DroidSpaces (`ravindu644/droidspaces-oss` / `Droidspaces/droidspaces-backports`)**:
  - Applied `cgroup_add_file()` `CGRP_ROOT_NOPREFIX` symlink restoration in `kernel/cgroup/cgroup.c`.
  - Backported `STATX_MNT_ID`, `STATX_ATTR_MOUNT_ROOT`, `utimensat(AT_EMPTY_PATH)`, and `faccessat2` (`439`) across `fs/stat.c`, `fs/utimes.c`, `fs/open.c`, `include/`, and ARM/ARM64 syscall tables (with `fs/stat.c` and `fs/open.c` merged cleanly alongside SUSFS v2.4.0 hooks).
  - Enabled DroidSpaces container/namespace/cgroup/netfilter options in `arch/arm64/configs/spark.config` (`SYSVIPC`, `POSIX_MQUEUE`, `IPC_NS`, `CGROUP_DEVICE`, `CGROUP_PIDS`, `CGROUP_NET_PRIO`, `CFS_BANDWIDTH`, `DEVTMPFS`, `TMPFS_POSIX_ACL`, `TMPFS_XATTR`, `FW_LOADER_USER_HELPER`, `NF_TABLES`, `NETFILTER_XT_MATCH_ADDRTYPE`, `NETFILTER_XT_SET`, `IP6_NF_NAT`, `IP6_NF_TARGET_MASQUERADE`, `MACVLAN`, `USER_NS`).

## 5. Game / AxionOS Compatibility Fix (ax_dragonite)
- **Root Cause Fixed (Mortal Kombat / game launch NULL pointer dereference at `0x00000000000000f8`)**: AxionOS ROMs force-load a prebuilt out-of-tree `/vendor/lib/modules/ax_dragonite.ko` at boot because `vendor/begonia.config` enabled `CONFIG_MODULE_FORCE_LOAD=y`. Because its compiled `task_struct`/`signal_struct` offsets did not match this kernel's ABI (`module_layout` mismatch), launching games triggered `nta_affinity_write` -> `axd_set_affinity` -> `for_each_thread` -> `strncmp(0xf8, ...)` inside `rcu_read_lock()`, panicking the kernel.
- **In-tree `ax_dragonite` (`drivers/misc/ax_dragonite/`)**: Integrated the GPL-2.0-only AxDragonite driver from `AxionAOSP/android_device_axion_common` natively into the kernel (`CONFIG_AX_DRAGONITE=y`) with `refcount_inc_not_zero()` + `PF_EXITING` guards during RCU thread traversal.
- **Module Force-Load Disabled (`arch/arm64/configs/spark.config`)**: Set `# CONFIG_MODULE_FORCE_LOAD is not set` to prevent `/vendor/bin/modprobe` from force-loading ABI-incompatible prebuilt `.ko` modules over the built-in kernel.

## 6. Battery Calibration, Fast Charging & USB OTG Fixes (from 4.14 `OGxSKY/kernel_xiaomi_mt6785`)
- **PMIC AUXADC `imix_r` / `IMP` Gauge Integration (`drivers/iio/adc/mt635x-auxadc.c`)**: Under `CONFIG_MTK_GAUGE_VERSION=30`, wired `auxadc_get_imp_ibat()` to `-battery_get_bat_current()` and bypassed the missing `"mtk-gauge"` `power_supply` lookup in `auxadc_cali_imix_r()` (which previously logged `auxadc_cali_imix_r gauge disabled, skip` on every suspend and skipped resistance calibration).
- **`battery_get_uisoc()` Boot-Mode Lookup (`drivers/misc/mediatek/power/mt6785/mtk_battery_intf.c`)**: Restored `get_boot_mode()` check and `gm->ui_soc` return path from 4.14 instead of reading uninitialized `gm->boot_mode`.
- **Charger Voltage / OVP Limits (`arch/arm64/boot/dts/mediatek/begonia-mt6785.dtsi`)**: Set `battery_cv = <4390000>` and `max_charger_voltage = <10500000>` on `&charger` (matching 4.14 instead of 4.19's `6500000` VBUS OVP cap that blocked 9V PD fast charging).
- **USB OTG Boost & Dual-Charger Support (`drivers/misc/mediatek/extcon/extcon-mtk-usb.c`)**: Restored 4.14 `boost_manager.c` behavior in `mtk_usb_extcon_set_vbus_v1()` — raised OTG boost current limit from `500000` uA to `1800000` uA (1.8 A), enabled/disabled OTG on `secondary_charger` (`smb1351`) alongside `primary_charger` (`mt6360`), and restored the 30-second `alarmtimer` WDT kick (`charger_dev_kick_wdt`).
- **Build Workflow (`spark-4.19-bakasu-fix`)**: Added `.github/workflows/build-spark-fix.yml` while keeping `.github/workflows/build-spark.yml` and the `spark-4.19-bakasu` branch untouched.
