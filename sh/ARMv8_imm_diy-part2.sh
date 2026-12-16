#!/bin/bash
#
# Copyright (c) 2019-2020 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part2.sh
# Description: OpenWrt DIY script part 2 (After Update feeds)
#

echo "开始 自定义（ARMv8_imm_diy-part2） 配置……"
echo "========================="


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
  pkg=`echo $@ | tr ' ' '\n' | rev | cut -d'/' -f 1 | rev | tr '\n' ' ' `
  #git checkout $branch -- $@
  [ -d ../package/custom ] && cd ../package/custom && rm -rf $pkg && cd "$rootdir"/temp_sparse
  mv $@ ../
  cd ../
  rm -rf temp_sparse
}
  
function git_svn() {
  #branch="$1" rurl="$2" localdir="$3" && shift 3
  branch="$1" rurl="$2" && shift 2
  rootdir="$PWD"
  git clone -b $branch --depth 1 --filter=blob:none --sparse $rurl temp_svn
  #git clone -b $branch --single-branch --no-tags --depth 1 --filter=blob:none --no-checkout $rurl temp_svn
  cd temp_svn
  git sparse-checkout init --cone
  git sparse-checkout set $@
  #pkg=`echo $@ | tr ' ' '\n' | rev | cut -d'/' -f 1 | rev | tr '\n' ' ' `
  #git checkout $branch -- $@
  #[ -d ../package/custom ] && cd ../package/custom && rm -rf $pkg && cd "$rootdir"/temp_svn
  mv $@ ../package/custom/
  cd ..
  rm -rf temp_svn
}
  
function merge_package(){
    branch=`echo $1 | rev | cut -d'/' -f 1 | rev`
    repo=`echo $2 | rev | cut -d'/' -f 1 | rev`
    pkg=`echo $3 | rev | cut -d'/' -f 1 | rev`
	rootdir="$PWD"
    # find package/ -follow -name $pkg -not -path "package/custom/*" | xargs -rt rm -rf
    git clone -b $1 --depth=1 --single-branch $2
    #[ -d package/custom ] && cd package/custom && rm -rf $3 && cd "$rootdir"
    mv $3 package/custom/
    rm -rf $repo
}

rm -rf package/custom2; mkdir package/custom2

##########固件配置修改#########
# 修改默认IP
sed -i 's/192.168.1.1/192.168.123.2/g' package/base-files/files/bin/config_generate

#修改主机名
#sed -i "s/hostname='OpenWrt'/hostname='phicomm-N1'/g" package/base-files/files/bin/config_generate

#web登陆密码从password修改为空
#sed -i 's/$1$V4UetPzk$CYXluq4wUazHjmCDBCqXF.//g' openwrt/package/lean/default-settings/files/zzz-default-settings

#固件版本号添加个人标识和日期
#sed -i "s/DISTRIB_DESCRIPTION='OpenWrt '/DISTRIB_DESCRIPTION='FICHEN(\$\(TZ=UTC-8 date +%Y-%m-%d\))@OpenWrt '/g" package/lean/default-settings/files/zzz-default-settings

#编译的固件文件名添加日期
#sed -i 's/IMG_PREFIX:=$(VERSION_DIST_SANITIZED)/IMG_PREFIX:=$(shell TZ=UTC-8 date "+%Y%m%d-%H%M")-$(VERSION_DIST_SANITIZED)/g' include/image.mk

#修改插件位置
# luci-app-openvpn
sed -i 's/services/vpn/g'  feeds/luci/applications/luci-app-openvpn/luasrc/controller/openvpn.lua
sed -i 's/services/vpn/g'  feeds/luci/applications/luci-app-openvpn/luasrc/model/cbi/openvpn.lua
sed -i 's/services/vpn/g'  feeds/luci/applications/luci-app-openvpn/luasrc/view/openvpn/pageswitch.htm

#luci-app-frpc
sed -i 's/"services"/"vpn"/g'  feeds/luci/applications/luci-app-frpc/luasrc/controller/frp.lua
sed -i 's/"services"/"vpn"/g'  feeds/luci/applications/luci-app-frpc/luasrc/model/cbi/frp/basic.lua
sed -i 's/"services"/"vpn"/g'  feeds/luci/applications/luci-app-frpc/luasrc/model/cbi/frp/config.lua
sed -i 's/\[services\]/\[vpn\]/g'  feeds/luci/applications/luci-app-frpc/luasrc/view/frp/frp_status.htm

#luci-app-frps
sed -i 's/"services"/"vpn"/g'  feeds/luci/applications/luci-app-frps/luasrc/controller/frps.lua
sed -i 's/\[services\]/\[vpn\]/g'  feeds/luci/applications/luci-app-frps/luasrc/view/frps/frps_status.htm

#luci-app-nps（修改nps显示位置）
sed -i 's/"services"/"vpn"/g'  feeds/luci/applications/luci-app-nps/luasrc/controller/nps.lua
sed -i 's/\[services\]/\[vpn\]/g'  feeds/luci/applications/luci-app-nps/luasrc/view/nps/nps_status.htm

#禁用nginx，启用uhttpd
[ -e package/lean/default-settings/files/zzz-default-settings ] && sed -i '/exit 0/i /etc/init.d/nginx disable' package/lean/default-settings/files/zzz-default-settings
[ -e package/lean/default-settings/files/zzz-default-settings ] && sed -i '/exit 0/i /etc/init.d/nginx stop' package/lean/default-settings/files/zzz-default-settings
[ -e package/lean/default-settings/files/zzz-default-settings ] && sed -i '/exit 0/i /etc/init.d/uhttpd enable' package/lean/default-settings/files/zzz-default-settings
[ -e package/lean/default-settings/files/zzz-default-settings ] && sed -i '/exit 0/i /etc/init.d/uhttpd start' package/lean/default-settings/files/zzz-default-settings



##########固件主题添加&修改#########
#更换lede源码中自带argon主题和design主题（jS版）
[ -e package/lean/default-settings/files/zzz-default-settings ] && rm -rf feeds/luci/themes/luci-theme-argon feeds/fichenx/luci-theme-argon && git clone https://github.com/jerrykuku/luci-theme-argon.git feeds/luci/themes/luci-theme-argon
#[ -e package/lean/default-settings/files/zzz-default-settings ] && rm -rf feeds/luci/themes/luci-theme-design && git_sparse_clone main "https://github.com/fichenx/packages" "temp" luci-theme-design && mv -n luci-theme-design feeds/luci/themes/luci-theme-design
#[ -e package/lean/default-settings/files/zzz-default-settings ] && rm -rf feeds/luci/applications/luci-app-design-config && git_sparse_clone main "https://github.com/fichenx/packages" "temp" luci-app-design-config && mv -n luci-theme-design feeds/luci/applications/luci-app-design-config

#新增主题：7Dollar（ucode/JS，明暗+多配色）、Aurora（Vite+Tailwind）
#注意：diy-part2 在 feeds install -a 之后执行，直接 clone 进 feeds/luci/themes 不会生成
#package/feeds 链接，make defconfig 会把 CONFIG_PACKAGE_luci-theme-* 当未知符号静默丢弃
#（曾导致固件里只有 argon/design，没有这两款）。改为放入 package/custom（始终参与扫描），
#并清理 feeds 下的旧位置避免重复定义
mkdir -p package/custom
rm -rf feeds/luci/themes/luci-theme-7dollar feeds/luci/themes/luci-theme-aurora
rm -rf package/custom/luci-theme-7dollar package/custom/luci-theme-aurora
git clone --depth 1 https://github.com/itsmaiGe/luci-theme-7dollar package/custom/luci-theme-7dollar || echo "警告：luci-theme-7dollar 克隆失败"
git clone --depth 1 https://github.com/eamonxg/luci-theme-aurora package/custom/luci-theme-aurora || echo "警告：luci-theme-aurora 克隆失败"

#新增主题：Vantage（console 风格，含配套 app）、Carbon（Apple 风格）
#Vantage 是多包仓库（主题 + 3 个 app 各自独立目录），整体放进 package/custom 会因
#层级过深（package/custom/x/y/Makefile）不被构建系统扫描，这里逐个子目录复制出来
rm -rf package/custom/luci-theme-vantage package/custom/luci-app-vantage \
       package/custom/luci-app-vantage-traffic package/custom/luci-app-vantage-aps \
       package/custom/luci-theme-carbon
if git clone --depth 1 https://github.com/anothaDev/luci-theme-vantage /tmp/vantage-src; then
  for d in luci-theme-vantage luci-app-vantage luci-app-vantage-traffic luci-app-vantage-aps; do
    [ -d "/tmp/vantage-src/$d" ] && cp -a "/tmp/vantage-src/$d" package/custom/
  done
  rm -rf /tmp/vantage-src
else
  echo "警告：luci-theme-vantage 克隆失败"
fi
git clone --depth 1 https://github.com/mrjoechen/luci-theme-carbon package/custom/luci-theme-carbon || echo "警告：luci-theme-carbon 克隆失败"

#修复 carbon 主题概览「外网 IP / 外网 IPv6」显示为本地地址的问题：
#主题默认读“带默认路由的上行接口地址”，旁路由（无 wan、默认路由走 lan）下回退成
#局域网地址，与「局域网 IP」重复；IPv6 也只显示本机接口地址且被 CSS 截断。
#构建期直接给主题打补丁：新增公网探测 RPC（120s 缓存+文件锁）并并入主题 ACL，
#前端优先展示探测到的真实公网地址，CSS 不再截断 IPv6。失败不阻断编译。
if [ -d package/custom/luci-theme-carbon ] && command -v python3 >/dev/null 2>&1; then
  python3 "$(dirname "$0")/patch-carbon-theme.py" package/custom/luci-theme-carbon || echo "警告：carbon 主题补丁应用失败"
else
  echo "警告：跳过 carbon 主题补丁（目录不存在或无 python3）"
fi

#关闭 LuCI 的 .ut 模板预编译（luci.mk 第20行 LUCI_MINIFY_UT?=1，对应 ucode -cno-interp）
#原因：预编译在编译主机上执行，host ucode 只能解析 luci.mk 里声明为 dynlink 的 C 模块
#（luci.core/digest/uci 等），无法解析主题自带的 .uc 模块；7dollar 的模板里有
#import { model as boardModel } from 'luci.7dollar'，于是报
#Syntax error: Unable to resolve path for module 'luci.7dollar' 导致编译失败。
#关闭后模板以源码打包，由设备端 ucode 在运行时按 /usr/share/ucode 解析，等于回到旧行为。
if grep -q '^LUCI_MINIFY_UT?=1' feeds/luci/luci.mk; then
  sed -i 's/^LUCI_MINIFY_UT?=1/LUCI_MINIFY_UT?=0/' feeds/luci/luci.mk
else
  echo "警告：feeds/luci/luci.mk 中未找到 LUCI_MINIFY_UT?=1，跳过"
fi

#修改默认主题
#sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/luci/themes/luci-theme-argon/root/etc/uci-defaults/30_luci-theme-argon
#sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/luci/themes/luci-theme-argon-mod/root/etc/uci-defaults/90_luci-theme-argon
#sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/luci/themes/luci-theme-bootstrap/root/etc/uci-defaults/30_luci-theme-bootstrap
#sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/luci/themes/luci-theme-material/root/etc/uci-defaults/30_luci-theme-material
#sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/luci/themes/luci-theme-netgear/root/etc/uci-defaults/30_luci-theme-netgear
#sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/fichenx/luci-theme-opentomcat/files/30_luci-theme-opentomcat
#sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' package/luci-theme-opentomcat/files/30_luci-theme-opentomcat
#sed -i 's|luci-theme-bootstrap|luci-theme-design|g' feeds/luci/collections/luci/Makefile

#luci-theme-design 上游 dev/js 分支最后更新于 2023-04，适配的是旧版 LuCI，
#在新固件（ucode LuCI）上显示异常，且没有适配新固件的分支，已移除；
#集合仍然使用默认的 luci-theme-bootstrap，默认主题由 argon 的 uci-defaults 设置


##########添加&修改插件#########


#添加turboacc
#curl -sSL https://raw.githubusercontent.com/chenmozhijin/turboacc/luci/add_turboacc.sh -o add_turboacc.sh && bash add_turboacc.sh
sed -i '/^CONFIG_PACKAGE_luci-app-turboacc=y$/d' .config

# 晶晨宝盒修改默认配置
#sed -i "s|https.*/amlogic-s9xxx-openwrt|https://github.com/breakingbadboy/OpenWrt|g" package/luci-app-amlogic/root/etc/config/amlogic
#sed -i "s|http.*/library|https://github.com/breakingbadboy/OpenWrt/opt/kernel|g" package/luci-app-amlogic/root/etc/config/amlogic
#sed -i "s|s9xxx_lede|ARMv8|g" package/luci-app-amlogic/root/etc/config/amlogic
#sed -i "s|.img.gz|..OPENWRT_SUFFIX|g" package/luci-app-amlogic/root/etc/config/amlogic

sed -i "s|https.*/OpenWrt|https://github.com/fichenx/Actions-OpenWrt|g" package/luci-app-amlogic/root/etc/config/amlogic
sed -i "s|opt/kernel|https://github.com/breakingbadboy/OpenWrt/releases/tag/kernel_stable|g" package/luci-app-amlogic/root/etc/config/amlogic
sed -i "s|ARMv8|ARMv8(lede_js)|g" package/luci-app-amlogic/root/etc/config/amlogic
#sed -i "s|.img.gz|..OPENWRT_SUFFIX|g" package/luci-app-amlogic/root/etc/config/amlogic

sed -i "s|https.*/OpenWrt|https://github.com/fichenx/Actions-OpenWrt|g" feeds/fichenx/luci-app-amlogic/root/etc/config/amlogic
sed -i "s|opt/kernel|https://github.com/breakingbadboy/OpenWrt/releases/tag/kernel_stable|g" feeds/fichenx/luci-app-amlogic/root/etc/config/amlogic
sed -i "s|ARMv8|ARMv8(lede_js)|g" feeds/fichenx/luci-app-amlogic/root/etc/config/amlogic
#sed -i "s|.img.gz|..OPENWRT_SUFFIX|g" package/luci-app-amlogic/root/etc/config/amlogic

#overlay 压缩级别 zstd:6 -> zstd:1（S905X3 弱 CPU，zstd:6 在写 overlay 时开销明显；
#该脚本在固件更新时写入新 rootfs 的挂载参数与 rootflags，改这里才能让刷机后真正生效）
for f in package/luci-app-amlogic/root/usr/sbin/openwrt-update-amlogic \
         feeds/fichenx/luci-app-amlogic/root/usr/sbin/openwrt-update-amlogic; do
	[ -f "$f" ] && sed -i 's/^ZSTD_LEVEL=.*/ZSTD_LEVEL=1/' "$f"
done



#nps（修改nps源为yisier）
#rm -rf feeds/packages/net/nps
#git_sparse_clone master https://github.com/immortalwrt/packages net/nps && mv -n nps feeds/packages/net/nps
#cp -rf $GITHUB_WORKSPACE/res/nps feeds/packages/net/nps
#sed -i 's/PKG_SOURCE_URL:=.*/PKG_SOURCE_URL:=https:\/\/codeload.github.com\/yisier\/nps\/tar.gz\/v$(PKG_VERSION)?/g' feeds/packages/net/nps/Makefile
#sed -i 's/PKG_VERSION:=.*/PKG_VERSION:=0.26.18/g' feeds/packages/net/nps/Makefile
#sed -i 's/PKG_HASH:=.*/PKG_HASH:=29da044262071a1fa53ce7169c6427ee4f12fc0ada60ef7fb52fabfd165afe91/g' feeds/packages/net/nps/Makefile

#luci-app-nps（修改nps服务器允许域名）
sed -i 's/^server.datatype = "ipaddr"/--server.datatype = "ipaddr"/g' feeds/luci/applications/luci-app-nps/luasrc/model/cbi/nps.lua
sed -i 's/Must an IPv4 address/IPv4 address or domain name/g' feeds/luci/applications/luci-app-nps/luasrc/model/cbi/nps.lua
sed -i 's/Must an IPv4 address/IPv4 address or domain name/g' feeds/luci/applications/luci-app-nps/po/zh-cn/nps.po
sed -i 's/必须是 IPv4 地址/IPv4 地址或域名/g' feeds/luci/applications/luci-app-nps/po/zh-cn/nps.po




#添加luci-app-wechatpush(js版)
sed -i 's|CONFIG_PACKAGE_luci-app-serverchan=y|CONFIG_PACKAGE_luci-app-wechatpush=y|g' .config
rm -rf feeds/luci/applications/luci-app-wechatpush package/luci-app-serverchan
git clone -b master https://github.com/tty228/luci-app-wechatpush package/custom2/luci-app-wechatpush


#更换msd_lite源为修改版（可以反向代理）
#sed -i 's|PKG_SOURCE_URL:=.*|PKG_SOURCE_URL:=https://github.com/fichenx/msd_lite.git|g'  feeds/packages/net/msd_lite/Makefile
#sed -i 's|PKG_SOURCE_DATE:=.*|PKG_SOURCE_DATE:=2024-12-16|g'  feeds/packages/net/msd_lite/Makefile
#sed -i 's|PKG_SOURCE_VERSION:=.*|PKG_SOURCE_VERSION:=983f5c07527b0c87a6494db49eade57da3c516bf|g'  feeds/packages/net/msd_lite/Makefile
#sed -i 's|PKG_MIRROR_HASH:=.*|PKG_MIRROR_HASH:=11039120524d97a23ebf57f4ac494464cff6dd07a843c0b968ef818920361965|g'  feeds/packages/net/msd_lite/Makefile

#添加luci-app-lucky、lucky
mk_dir="feeds/fichenx/lucky/Makefile"
mk_lede_dir="feeds/packages/net/lucky/Makefile"
rm -rf feeds/luci/applications/luci-app-lucky feeds/packages/net/lucky
#git_svn main https://github.com/gdy666/luci-app-lucky luci-app-lucky lucky
git_sparse_clone main https://github.com/gdy666/luci-app-lucky luci-app-lucky && mv -n luci-app-lucky feeds/luci/applications/luci-app-lucky
git_sparse_clone main https://github.com/gdy666/luci-app-lucky lucky && mv -n lucky feeds/packages/net/lucky
##使用在线lucky万吉版本
#if [ -d "${mk_dir%/*}" ] && [ -f "$mk_dir" ]; then
#    sed -i 's|Linux_$(LUCKY_ARCH)|Linux_$(LUCKY_ARCH)_wanji|g' "$mk_dir"
#fi
#if [ -d "${mk_lede_dir%/*}" ] && [ -f "$mk_lede_dir" ]; then
#    sed -i 's|Linux_$(LUCKY_ARCH)|Linux_$(LUCKY_ARCH)_wanji|g' "$mk_lede_dir"
#fi
##使用本地lucky万吉版本
update_lucky() {
    local lucky_dir="feeds/packages/net/lucky"

    # 默认关闭lucky
    local lucky_conf="feeds/packages/net/lucky/files/luckyuci"
    if [ -f "$lucky_conf" ]; then
        sed -i "s/option enabled '1'/option enabled '0'/g" "$lucky_conf"
        sed -i "s/option logger '1'/option logger '0'/g" "$lucky_conf"
    fi

    # 从补丁文件名中提取版本号
    local version
    version=$(find "$GITHUB_WORKSPACE/res" -name "lucky_*.tar.gz" -printf "%f\n" | head -n 1 | sed -n 's/^lucky_\(.*\)_Linux.*$/\1/p')
    if [ -z "$version" ]; then
        echo "Warning: 未找到 lucky 补丁文件，跳过更新。" >&2
        return 0
    fi

    # feeds install -a 会同时提供 fichenx 源的 lucky 和 packages/net 的 lucky，
    # 实际编译的是 fichenx 那份（日志：Installing package 'lucky' from fichenx，
    # 产物 aarch64_generic/fichenx/lucky-3.5.0-r1.apk）。只改 packages/net 会导致
    # 本地 3.8.1 二进制被忽略、仍去下载上游 3.5.0，所以存在的路径全部对齐
    echo "正在更新 lucky Makefile..."
    # 版本号对齐：上游 PKG_VERSION 长期滞后（如 2.27.2/3.5.0），与替换进来的二进制版本不符
    local makefile_path patched=0
    for makefile_path in feeds/fichenx/lucky/Makefile feeds/packages/net/lucky/Makefile; do
        [ -f "$makefile_path" ] || continue
        if grep -q '^PKG_VERSION:=' "$makefile_path"; then
            sed -i "s/^PKG_VERSION:=.*/PKG_VERSION:=$version/" "$makefile_path"
            echo "  $makefile_path -> $version"
            patched=1
        fi
    done
    if [ "$patched" = 0 ]; then
        echo "Warning: 未找到可更新的 lucky Makefile。Skipping." >&2
        return 0
    fi

    # 上游 Build/Prepare 是从 $(DL_DIR)/$(PKG_SOURCE) 解包，只把本地文件放进 PKG_BUILD_DIR 不会被使用；
    # 预置同名文件到 dl/ 后 make download 因文件已存在而跳过下载
    local dl_dir="dl" f arch
    mkdir -p "$dl_dir"
    for f in "$GITHUB_WORKSPACE"/res/lucky_*_Linux_*.tar.gz; do
        [ -f "$f" ] || continue
        arch=$(basename "$f" | sed -n 's/^lucky_.*_Linux_\(.*\)_wanji.*\.tar\.gz$/\1/p')
        [ -n "$arch" ] && install -Dm644 "$f" "$dl_dir/lucky_${version}_Linux_${arch}.tar.gz"
    done
    echo "lucky $version 本地二进制已预置到 $dl_dir/"
}
update_lucky

#升级feeds/packages/net/smartdns
rm -rf feeds/packages/net/smartdns
git_sparse_clone main https://github.com/fichenx/openwrt-package smartdns && mv -n smartdns feeds/packages/net/smartdns
#强制smartdns单线程编译
sed -i 's/^PKG_BUILD_PARALLEL:=1/PKG_BUILD_PARALLEL:=0/' feeds/packages/net/smartdns/Makefile

#删除自带和breakingbadboy自定义版本的dockerd、docker及依赖containerd、runc，使用自定义docker版本
rm -rf feeds/fichenx/dockerd feeds/fichenx/docker feeds/fichenx/containerd feeds/fichenx/runc
rm -rf feeds/packages/utils/dockerd
#git_sparse_clone main https://github.com/fichenx/openwrt-package dockerd && mv -n dockerd feeds/packages/utils/dockerd
git_sparse_clone master https://github.com/coolsnowwolf/packages utils/dockerd && mv -n dockerd feeds/packages/utils/dockerd
rm -rf feeds/packages/utils/docker
#git_sparse_clone main https://github.com/fichenx/openwrt-package docker && mv -n docker feeds/packages/utils/docker
git_sparse_clone master https://github.com/coolsnowwolf/packages utils/docker && mv -n docker feeds/packages/utils/docker
rm -rf feeds/packages/utils/containerd
#git_sparse_clone main https://github.com/fichenx/openwrt-package containerd && mv -n containerd feeds/packages/utils/containerd
git_sparse_clone master https://github.com/coolsnowwolf/packages utils/containerd && mv -n containerd feeds/packages/utils/containerd
#sed -i 's/PKG_VERSION:=.*/PKG_VERSION:=2.2.0/g' feeds/packages/utils/containerd/Makefile
#sed -i 's/PKG_HASH:=.*/PKG_HASH:=86e7a268fc73f5332522baef86082c1d6c17986e2957a9ad842ead35d1080fca/g' feeds/packages/utils/containerd/Makefile
#sed -i 's/containerd-shim,containerd-shim-runc-v1,//g' feeds/packages/utils/containerd/Makefile
rm -rf feeds/packages/utils/runc
#git_sparse_clone main https://github.com/fichenx/openwrt-package runc && mv -n runc feeds/packages/utils/runc
git_sparse_clone  master https://github.com/coolsnowwolf/packages utils/runc && mv -n runc feeds/packages/utils/runc
#sed -i 's/PKG_VERSION:=.*/PKG_VERSION:=1.3.4/g' feeds/packages/utils/runc/Makefile
#sed -i 's/PKG_HASH:=.*/PKG_HASH:=a9f9646c4c8990239f6462b408b22d9aa40ba0473a9fc642b9d6576126495eee/g' feeds/packages/utils/runc/Makefile

#替换luci-app-timecontrol为gaobin89/luci-app-timecontrol
rm -rf feeds/luci/applications/luci-app-timecontrol
git_sparse_clone js https://github.com/gaobin89/luci-app-timecontrol luci-app-timecontrol && mv -n luci-app-timecontrol feeds/luci/applications/luci-app-timecontrol


#########修复编译错误#########

#注意:immortalwrt的include/netfilter.mk仍是旧结构,6.18内核下ip_tables.ko/x_tables.ko
#都是真实存在的模块,切勿照搬openwrt的"lt 6.12"门控,否则这两个ko不会被任何包打包,
#导致 kmod-nf-ipt6/kmod-ipt-core 报 missing dependencies(x_tables.ko / ip_tables.ko)
#x_tables.ko由下方kmod-nf-xtables独立打包;ip_tables.ko仍留在NF_IPT由kmod-nf-ipt打包

##修复elfutils编译错误
#1、修复lede版elfutils0.188版编译错误
#sed -i "s|TARGET_CFLAGS += -D_GNU_SOURCE -Wno-unused-result -Wno-format-nonliteral|TARGET_CFLAGS += -D_GNU_SOURCE -Wno-unused-result -Wno-format-nonliteral -Wno-error=use-after-free|g" package/libs/elfutils/Makefile
##2、修复替换后openwrt官方版elfutils0.191版elfutils编译错误
#sed -i "s|CONFIG_GCC_USE_VERSION_11|CONFIG_GCC_USE_VERSION_12|g" package/custom2/elfutils/Makefile
#rm -rf package/libs/elfutils
#git_sparse_clone master https://github.com/coolsnowwolf/lede package/libs/elfutils && mv -n elfutils package/libs/elfutils
#rm -rf package/libs/elfutils
#git_sparse_clone master https://github.com/openwrt/openwrt package/libs/elfutils && mv -n elfutils package/libs/elfutils


rm -rf tools/elfutils
git_sparse_clone master https://github.com/coolsnowwolf/lede tools/elfutils && mv -n elfutils tools/elfutils
#sed -i 's/PKG_VERSION:=.*/PKG_VERSION:=0.194/g' package/libs/elfutils/Makefile
#sed -i 's/PKG_HASH:=.*/PKG_HASH:=09e2ff033d39baa8b388a2d7fbc5390bfde99ae3b7c67c7daaf7433fbcf0f01e/g' package/libs/elfutils/Makefile
#sed -i \
#  -e 's/PKG_VERSION:=.*/PKG_VERSION:=0.194/' \
#  -e 's/PKG_HASH:=.*/PKG_HASH:=09e2ff033d39baa8b388a2d7fbc5390bfde99ae3b7c67c7daaf7433fbcf0f01e/' \
#  tools/elfutils/Makefile
#rm -rf tools/elfutils/patches/012-backport-mips-support-readelf.patch

#替换gettext-full和gnulib，修复gettext-full编译错误
rm -rf package/libs/gettext-full
git_sparse_clone master https://github.com/coolsnowwolf/lede package/libs/gettext-full && mv -n gettext-full package/libs/gettext-full
rm -rf tools/gnulib
git_sparse_clone master https://github.com/coolsnowwolf/lede tools/gnulib && mv -n gnulib tools/gnulib
#immortalwrt已把tools/libtool升到2.6.2，其官方gettext-full会在autogen.sh前先跑
#libtoolize刷新ltmain.sh/m4宏；换用的lede版Makefile缺这一步，导致host gettext编译报
#"libtool: Version mismatch error. This is libtool 2.5.4, but the definition of this
#LT_INIT comes from libtool 2.6.2"。按上游ce70be1f补回libtoolize，仅改一次
if ! grep -q 'libtoolize --copy --force' package/libs/gettext-full/Makefile; then
  sed -i 's|^\t\t\./autogen\.sh \\$|\t\t$(STAGING_DIR_HOST)/bin/libtoolize --copy --force \&\& \\\n\t\t$(AM_TOOL_PATHS) \\\n\t\t./autogen.sh \\|' package/libs/gettext-full/Makefile
fi


#取消编译libnetwork，防止出现冲突：
# * check_data_file_clashes: Package libnetwork wants to install file /workdir/openwrt/build_dir/target-aarch64_generic_musl/root-armvirt/usr/bin/docker-proxy
#         But that file is already provided by package  * dockerd 
# * opkg_install_cmd: Cannot install package libnetwork.
sed -i 's|CONFIG_PACKAGE_libnetwork=y|# CONFIG_PACKAGE_libnetwork is not set|g' .config


# NaïveProxy
#rm -rf package/naiveproxy
#git_sparse_clone main https://github.com/fichenx/openwrt-package naiveproxy && mv -n naiveproxy package/naiveproxy

#给n2n添加补丁文件，修正前两行语法顺序颠倒的错误
cp -rf $GITHUB_WORKSPACE/res/001-fix-cmake-compatibility.patch $GITHUB_WORKSPACE/openwrt/feeds/packages/net/n2n/patches/

#替换rust，修复rust编译错误
rm -rf feeds/packages/lang/rust
git_sparse_clone master https://github.com/coolsnowwolf/packages lang/rust && mv -n rust feeds/packages/lang/rust

#内核6.18把legacy表拆成NETFILTER_XTABLES_LEGACY/IP6_NF_IPTABLES_LEGACY，
#openwrt上游已把x_tables.ko独立成kmod-nf-xtables并让nf-ipt/ipt-core依赖它；
#immortalwrt尚未同步，仍把x_tables挂在nf-ipt的NF_IPT-m里，导致ip6_tables.ko
#（kmod-nf-ipt6）声明依赖x_tables却没有任何包提供该模块，打包自检
#“Package kmod-nf-ipt6 is missing dependencies: x_tables.ko”中断
#此处按上游结构补建kmod-nf-xtables（grep守卫，上游日后同步后不重复生效）
if ! grep -q 'KernelPackage/nf-xtables' package/kernel/linux/modules/netfilter.mk; then
sed -i 's/nf_add,NF_IPT,CONFIG_NETFILTER_XTABLES/nf_add,NF_XTABLES,CONFIG_NETFILTER_XTABLES/' include/netfilter.mk
cat >> package/kernel/linux/modules/netfilter.mk <<'EOF'

define KernelPackage/nf-xtables
  SUBMENU:=$(NF_MENU)
  TITLE:=Netfilter Xtables support
  KCONFIG:=$(KCONFIG_NF_XTABLES)
  FILES:=$(foreach mod,$(NF_XTABLES-m),$(LINUX_DIR)/net/$(mod).ko)
  AUTOLOAD:=$(call AutoProbe,$(notdir $(NF_XTABLES-m)))
endef

$(eval $(call KernelPackage,nf-xtables))
EOF
sed -i 's|^\(\s*\)AUTOLOAD:=\$(call AutoProbe,\$(notdir \$(NF_IPT-m)))$|\1AUTOLOAD:=$(call AutoProbe,$(notdir $(NF_IPT-m)))\n\1DEPENDS:=+kmod-nf-xtables|' package/kernel/linux/modules/netfilter.mk
sed -i 's|^\(\s*\)DEPENDS:=+kmod-nf-reject +kmod-nf-ipt +kmod-nf-log$|\1DEPENDS:=+kmod-nf-reject +kmod-nf-ipt +kmod-nf-log +kmod-nf-xtables|' package/kernel/linux/modules/netfilter.mk
#给kmod-nf-ipt6直接补+kmod-nf-xtables依赖(双保险:不依赖provides传递解析,
#确保nf-ipt6.provides直接并入kmod-nf-xtables提供的x_tables.ko)
sed -i 's|^\(\s*\)DEPENDS:=+kmod-nf-ipt +kmod-nf-log$|\1DEPENDS:=+kmod-nf-ipt +kmod-nf-log +kmod-nf-xtables|' package/kernel/linux/modules/netfilter.mk
fi

#移动硬盘调优（三条都已按本固件实际行为修正）：
#1) hd-idle 配置由 /usr/sbin/hdd-sync 在每次开机、每次插盘时按实际 /dev/sd* 生成。
#   本固件的 /etc/init.d/hd-idle 校验字段是 disk / idle_time_interval / idle_time_unit，
#   且必须 enabled>0 才会启动；字段写错或漏 enabled 会静默不运行（曾导致硬盘从不休眠）。
#2) fstab 的 global 段没有 options 参数，写进去的 noatime 不生效，
#   只能靠 hdd-sync 在挂载后 remount 补上（已实测 host 上 relatime 不变）。
#3) usb-storage delay_use=10 让 USB Hub 上双盘同时上电时枚举更稳；
#   usbcore 关闭自动挂起，避免硬盘盒被内核挂起后掉盘。

mkdir -p package/base-files/files/usr/sbin
cat > package/base-files/files/usr/sbin/hdd-sync <<'HDEOF'
#!/bin/sh
# 移动硬盘辅助：同步 hd-idle 配置、补 noatime、USB 参数
# 开机由 /etc/init.d/hdd-sync 调用，插盘由 /etc/hotplug.d/block/20-hdd-opt 调用

CONF=/etc/config/hd-idle
[ -f "$CONF" ] || : > "$CONF"

# 1) 每块检测到的 /dev/sdX 补一段 hd-idle（已有段保留，不动用户改过的休眠时间）
for d in /sys/block/sd*; do
	[ -e "$d" ] || continue
	name=$(basename "$d")
	grep -qE "option disk ['\"]?${name}['\"]?$" "$CONF" && continue
	{
		echo ""
		echo "config hd-idle"
		printf "\toption disk '%s'\n" "$name"
		printf "\toption enabled '1'\n"
		printf "\toption idle_time_interval '15'\n"
		printf "\toption idle_time_unit 'minutes'\n"
	} >> "$CONF"
done

# 2) 历史配置缺 enabled 时 hd-idle 不启动，逐段补齐
for sec in $(uci -q show hd-idle | sed -n "s/^hd-idle\.\([^.=]*\)\.disk=.*/\1/p"); do
	[ "$(uci -q get hd-idle.$sec.enabled)" = "1" ] || uci -q set hd-idle.$sec.enabled='1'
done
uci -q commit hd-idle

# 3) 已挂载的移动硬盘/eMMC 共享分区补 noatime
for mp in $(mount | sed -n 's#^/dev/[^ ]* on \(/mnt/[^ ]*\) type [a-z0-9]*.*#\1#p'); do
	mount -o remount,noatime "$mp" 2>/dev/null
done

# 4) USB 参数：关闭自动挂起、增加枚举延时
[ -w /sys/module/usbcore/parameters/autosuspend ] && echo -1 > /sys/module/usbcore/parameters/autosuspend 2>/dev/null
[ -w /sys/module/usb_storage/parameters/delay_use ] && echo 10 > /sys/module/usb_storage/parameters/delay_use 2>/dev/null

# 5) 确保 hd-idle 运行
/etc/init.d/hd-idle enable 2>/dev/null
/etc/init.d/hd-idle restart 2>/dev/null

exit 0
HDEOF
chmod +x package/base-files/files/usr/sbin/hdd-sync

mkdir -p package/base-files/files/etc/init.d
cat > package/base-files/files/etc/init.d/hdd-sync <<'HDEOF'
#!/bin/sh /etc/rc.common

START=45
STOP=10

start() {
	/usr/sbin/hdd-sync
}
HDEOF
chmod +x package/base-files/files/etc/init.d/hdd-sync

mkdir -p package/base-files/files/etc/hotplug.d/block
cat > package/base-files/files/etc/hotplug.d/block/20-hdd-opt <<'HDEOF'
#!/bin/sh
# 新硬盘插入后同步 hd-idle 配置并补 noatime
[ "$ACTION" = "add" ] || exit 0
case "$DEVNAME" in
	/dev/sd*) ;;
	*) exit 0 ;;
esac
sleep 2
/usr/sbin/hdd-sync
HDEOF
chmod +x package/base-files/files/etc/hotplug.d/block/20-hdd-opt

mkdir -p package/base-files/files/etc/uci-defaults
cat > package/base-files/files/etc/uci-defaults/99-hdd-tune <<'HDEOF'
#!/bin/sh
# 首次启动执行一次：启用 hdd-sync、设置 SMB 默认共享

/etc/init.d/hdd-sync enable 2>/dev/null
/usr/sbin/hdd-sync

# SMB 默认共享 /mnt（仅当没有任何共享配置时；双盘场景不写死单盘路径）
if [ -f /etc/config/samba4 ] && ! uci -q get samba4.@share[0]; then
	uci -q batch <<EOF
add samba4 share
set samba4.@share[-1].name='usb'
set samba4.@share[-1].path='/mnt'
set samba4.@share[-1].read_only='no'
set samba4.@share[-1].guest_ok='yes'
set samba4.@share[-1].create_mask='0666'
set samba4.@share[-1].dir_mask='0777'
commit samba4
EOF
fi

exit 0
HDEOF
chmod +x package/base-files/files/etc/uci-defaults/99-hdd-tune

# LuCI「上传安装」默认执行 apk add /tmp/upload.apk，而 apk 对本地包强制验签，
# 第三方主题/插件的包会直接报 UNTRUSTED signature（exit 99）。构建期先打补丁，
# 同时开机脚本 /etc/init.d/apk-feedfix 会在没打上时自动补一次（双保险）
PMC=$(find feeds -path "*/luci-app-package-manager/root/usr/libexec/package-manager-call" 2>/dev/null | head -n 1)
if [ -n "$PMC" ]; then
	if grep -q "allow-untrusted" "$PMC"; then
		echo "package-manager-call 已含 --allow-untrusted：$PMC"
	else
		sed -i 's|pkmcmd="\$cmd \$action \$@"|apk_extra=""; case "$ipkg_bin:$action" in apk:add) apk_extra="--allow-untrusted";; esac\n\t\t\t\tpkmcmd="$cmd $action $apk_extra $@"|' "$PMC"
		sed -i 's|\$cmd \$action "\$@" </dev/null|$cmd $action $apk_extra "$@" </dev/null|' "$PMC"
		if grep -q "allow-untrusted" "$PMC"; then
			echo "已为界面安装补 --allow-untrusted：$PMC"
		else
			echo "警告：$PMC 构建期补丁未生效（开机脚本仍会尝试）"
		fi
	fi
else
	echo "警告：未找到 package-manager-call，跳过（开机脚本仍会尝试）"
fi

# aarch64_generic 下的 fichenx/、video/ 两个源在下载站是 404，apk update 会报
# "unexpected end of file" 并拖慢安装。distfeeds.list 每次刷机都会重建，故在开机时清理。
# 同一脚本还会检查 package-manager-call 是否带上 --allow-untrusted，没带上就补一次，
# 这样即使上游改版导致构建期补丁失效，刷完机开机也能自愈。
cat > package/base-files/files/etc/init.d/apk-feedfix <<'EOF'
#!/bin/sh /etc/rc.common
START=19

patch_pmc() {
	local pmc=/usr/libexec/package-manager-call
	[ -f "$pmc" ] || return 0
	grep -q 'allow-untrusted' "$pmc" && return 0
	# busybox sed 不支持替换串里的 \n，分三步插入/改写
	sed -i '/pkmcmd="\$cmd \$action \$@"/i apk_extra=""; case "$ipkg_bin:$action" in apk:add) apk_extra="--allow-untrusted";; esac' "$pmc"
	sed -i 's|pkmcmd="\$cmd \$action \$@"|pkmcmd="$cmd $action $apk_extra $@"|' "$pmc"
	sed -i 's|\$cmd \$action "\$@" </dev/null|$cmd $action $apk_extra "$@" </dev/null|' "$pmc"
}

boot() {
	for f in /etc/apk/repositories.d/*.list; do
		[ -f "$f" ] || continue
		sed -i -E '\#/(fichenx|video)/packages\.adb$#d' "$f"
	done
	patch_pmc
}
EOF
chmod +x package/base-files/files/etc/init.d/apk-feedfix
mkdir -p package/base-files/files/etc/rc.d
ln -sf ../init.d/apk-feedfix package/base-files/files/etc/rc.d/S19apk-feedfix

#5) 强制移除 cpustat（perl 脚本，登录横幅 30-sysinfo.sh 调 4 次，perl 5.44
#   下 perlbase-* 拆分太碎，hires.so 与 hires.pm 版本漂移后连不上）。
#   横幅脚本本身已完整实现无 cpustat 的纯 shell fallback（uptime/
#   /proc/cpuinfo 等），只要 /usr/bin/cpustat 不存在就会走 fallback 分支。
#   因此 config 里也不再装 perl 全家桶（之前装 perl + perlbase-* 就是为了 cpustat）。
find package -name cpustat -path '*/files/*' 2>/dev/null | while read f; do rm -f "$f"; done
# 如果 cpustat 来自某个单独的 feed 包，直接从 .config 去掉它
sed -i '/^CONFIG_PACKAGE_cpustat=y$/d' .config

echo "========================="
echo " 自定义(ARMv8_imm_diy-part2) 配置完成……"
