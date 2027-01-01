#!/usr/bin/env bash
# RedMi-AX6_plus_imm / RedMi-AX6_plus_libwrt 的设备自定义脚本（feeds 更新之前）。
# ARMv8 结构约定：设备差异集中在 diy-part1 / diy-part2 两个入口，构建骨架在 sh/lib。
# 由 sh/build.sh source 后在 feeds update 之前调用 ax6_diy_part1。
# 可用全局变量：BUILD_ROOT、BUILD_DIR、ORCH_ROOT、ASSET_DIR、CONFIG_DIR、INI_FILE

ax6_diy_part1() {
    echo "开始 AX6 设备自定义（feeds 更新前）……"

    # feeds.conf 定制：去掉注释行与多余源，追加 openwrt-bandix 源，并补齐 bpf.mk
    prepare_feeds_conf

    echo "AX6 feeds 更新前准备完成。"
}
