#!/usr/bin/env bash
# RedMi-AX6_plus_imm / RedMi-AX6_plus_libwrt 的设备自定义脚本。
# ARMv8 结构约定：设备差异全部落在本文件与 ax6_imm_diy-part1.sh，构建骨架在 sh/lib。
# 由 sh/build.sh source，并按阶段调用：
#   ax6_diy_part2_pre_install   feeds 更新完成、feeds install 之前
#   ax6_diy_part2_post_install  feeds install 完成之后
# 可用全局变量：BUILD_ROOT、BUILD_DIR、ORCH_ROOT、ASSET_DIR、CONFIG_DIR、Dev

function git_sparse_clone() {
  branch="$1" rurl="$2" && shift 2
  rootdir="$PWD"
  git clone -b $branch --depth 1 --filter=blob:none --sparse $rurl temp_sparse || {
    echo "克隆仓库失败：$rurl"
    return 1
  }
  cd temp_sparse || {
    echo "进入目录失败：temp_sparse"
    return 1
  }
  git sparse-checkout init --cone
  git sparse-checkout set $@
  pkg=$(echo $@ | tr ' ' '\n' | rev | cut -d'/' -f 1 | rev | tr '\n' ' ')
  [ -d ../package/custom ] && cd ../package/custom && rm -rf $pkg && cd "$rootdir"/temp_sparse
  mv $@ ../
  cd ../
  rm -rf temp_sparse
}

function git_svn() {
  branch="$1" rurl="$2" && shift 2
  rootdir="$PWD"
  git clone -b $branch --depth 1 --filter=blob:none --sparse $rurl temp_svn
  cd temp_svn
  git sparse-checkout init --cone
  git sparse-checkout set $@
  mv $@ ../package/custom/
  cd ..
  rm -rf temp_svn
}

function merge_package(){
    branch=$(echo $1 | rev | cut -d'/' -f 1 | rev)
    repo=$(echo $2 | rev | cut -d'/' -f 1 | rev)
    pkg=$(echo $3 | rev | cut -d'/' -f 1 | rev)
    rootdir="$PWD"
    git clone -b $1 --depth=1 --single-branch $2
    mv $3 package/custom/
    rm -rf $repo
}

# 用 res/ 下的本地 lucky 万吉二进制替换上游下载，并把 PKG_VERSION 对齐到本地包版本
update_lucky() {
    # 固件里实际生效的 lucky 来自 custom_feed，而不是 feeds/packages/net/lucky，
    # 因此版本对齐和 luckyuci 默认值都必须落在 custom_feed 的包目录上。
    local lucky_dirs=(
        "$BUILD_ROOT/feeds/custom_feed/lucky"
        "$BUILD_ROOT/package/feeds/custom_feed/lucky"
    )
    local lucky_dir lucky_conf makefile_path version patched=0

    for lucky_dir in "${lucky_dirs[@]}"; do
        lucky_conf="$lucky_dir/files/luckyuci"
        [ -f "$lucky_conf" ] || continue
        # 默认关闭 lucky
        sed -i "s/option enabled '1'/option enabled '0'/g" "$lucky_conf"
        sed -i "s/option logger '1'/option logger '0'/g" "$lucky_conf"
    done

    # 从包文件名中提取版本号
    version=$(find "$ORCH_ROOT/res" -name "lucky_*.tar.gz" -printf "%f\n" | head -n 1 | sed -n 's/^lucky_\(.*\)_Linux.*$/\1/p')
    if [ -z "$version" ]; then
        echo "Warning: 未找到 lucky 二进制包，跳过更新。" >&2
        return 0
    fi

    echo "正在更新 lucky Makefile..."
    # 版本号对齐：custom_feed 的 PKG_VERSION 与 res 下的二进制版本不符
    for lucky_dir in "${lucky_dirs[@]}"; do
        makefile_path="$lucky_dir/Makefile"
        [ -f "$makefile_path" ] || continue
        if grep -q '^PKG_VERSION:=' "$makefile_path"; then
            sed -i "s/^PKG_VERSION:=.*/PKG_VERSION:=$version/" "$makefile_path"
            patched=1
        fi
    done
    if ((patched == 0)); then
        echo "Warning: 未找到 custom_feed lucky Makefile，版本未对齐。" >&2
        return 0
    fi

    # 上游 Build/Prepare 从 $(DL_DIR)/$(PKG_SOURCE) 解包，预置同名文件后 make download 会跳过下载
    local dl_dir="$BUILD_ROOT/dl" f arch vname
    mkdir -p "$dl_dir"
    for f in "$ORCH_ROOT"/res/lucky_*_Linux_*.tar.gz; do
        [ -f "$f" ] || continue
        arch=$(basename "$f" | sed -n 's/^lucky_.*_Linux_\(.*\)_wanji.*\.tar\.gz$/\1/p')
        [ -n "$arch" ] || continue
        vname="lucky_"$version"_Linux_"$arch".tar.gz"
        install -Dm644 "$f" "$dl_dir/$vname"
    done
    echo "lucky $version 本地二进制已预置到 $dl_dir/"
}

# 包级替换与源码覆盖（原 sh/ax6_imm_diy-part2.sh 主体）
ax6_package_overrides() {
    echo "开始 AX6 包级替换……"
    echo "========================="

    # 给 n2n 添加补丁文件，修正前两行语法顺序颠倒的错误；同时删除失效补丁
    if [ -d "$BUILD_ROOT/feeds/packages/net/n2n/patches" ]; then
        \cp -f "$ORCH_ROOT/res/patch/001-fix-cmake-compatibility.patch" "$BUILD_ROOT/feeds/packages/net/n2n/patches/"
        \rm -f "$BUILD_ROOT/feeds/packages/net/n2n/patches/110-cmake.patch"
    else
        echo "提示：未找到 n2n 包，跳过 n2n 补丁处理。"
    fi

    # 替换 luci-app-timecontrol 为 gaobin89/luci-app-timecontrol
    \rm -rf "$BUILD_ROOT/feeds/luci/applications/luci-app-timecontrol"
    \rm -rf "$BUILD_ROOT/package/luci-app-timecontrol"
    git_sparse_clone js https://github.com/gaobin89/luci-app-timecontrol luci-app-timecontrol &&
        mv -n luci-app-timecontrol "$BUILD_ROOT/package/luci-app-timecontrol"

    # 添加 luci-app-lucky、lucky（改用 gdy666 上游最新源码）
    \rm -rf "$BUILD_ROOT/feeds/luci/applications/luci-app-lucky" "$BUILD_ROOT/feeds/packages/net/lucky"
    git_sparse_clone main https://github.com/gdy666/luci-app-lucky luci-app-lucky &&
        mv -n luci-app-lucky "$BUILD_ROOT/feeds/luci/applications/luci-app-lucky"
    git_sparse_clone main https://github.com/gdy666/luci-app-lucky lucky &&
        mv -n lucky "$BUILD_ROOT/feeds/packages/net/lucky"

    # 使用 res/ 下的本地 lucky 万吉版本
    update_lucky

    # 替换 smartdns 为 fichenx/openwrt-package 版本，并强制单线程编译
    \rm -rf "$BUILD_ROOT/feeds/packages/net/smartdns"
    git_sparse_clone js https://github.com/fichenx/openwrt-package smartdns &&
        mv -n smartdns "$BUILD_ROOT/feeds/packages/net/smartdns"
    sed -i 's/^PKG_BUILD_PARALLEL:=1/PKG_BUILD_PARALLEL:=0/' "$BUILD_ROOT/feeds/packages/net/smartdns/Makefile"

    echo "========================="
    echo "AX6 包级替换完成。"
}

# feeds 更新完成、feeds install 之前执行
ax6_diy_part2_pre_install() {
    # 清理与 custom_feed 替换包冲突的上游包
    remove_unwanted_packages
    remove_tweaked_packages

    # 注册本地 custom_feed 源（fichenx/openwrt-package）
    install_custom_feed

    # 源码树与 feeds 工作树修正（原外部 update.sh 的 pre-install 阶段，顺序不可调整）
    fix_default_set
    fix_miniupnpd
    update_golang
    change_dnsmasq2full
    fix_mk_def_depends

    update_default_lan_addr
    remove_something_nss_kmod
    update_ath11k_fw
    change_cpuusage
    add_ax6600_led
    set_custom_task
    apply_passwall_fixes
    update_nss_pbuf_performance
    set_build_signature
    update_nss_diag
    update_menu_location
    fix_compile_coremark
    update_dnsmasq_conf
    add_backup_info_to_sysupgrade
    update_mosdns_deconfig
    disable_netwiz_proxy_wakeup
    fix_netwiz_permissions
    update_oaf_deconfig
    add_quickfile
    ensure_rust_feed
    fix_rust_compile_error
    update_smartdns
    update_mwan3_fw4
    update_pbr
    update_diskman
    update_dockerman
    set_nginx_default_config
    update_uwsgi_limit_as
    update_vantage
    update_nginx_ubus_module
    check_default_settings
    install_opkg_distfeeds
    remove_attendedsysupgrade
    fix_kconfig_recursive_dependency
    fix_nf_conntrack_bridge_package_split
    fix_cups_libcups_avahi_depends
}

# feeds install 之后执行
ax6_diy_part2_post_install() {
    # 安装结果校验与安装后修正（原外部 update.sh 的 post-install 阶段）
    verify_custom_feed_installed_paths
    docker_stack_sync_nftables_compat "$BUILD_DIR" "0"
    update_script_priority
    update_geoip
    fix_openssl_ktls
    fix_opkg_check
    fix_netfilter_kmod_clash
    fix_quectel_cm
    install_pbr_cmcc

    # 包级替换与源码覆盖
    ax6_package_overrides
}
