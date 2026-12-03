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

echo "开始 自定义（fichen） 配置……"
echo "========================="

#启用ccache编译器缓存，加速每日重复编译（仅作用于编译主机，不改变固件产物）
#CONFIG_CCACHE位于DEVEL菜单下，默认缓存目录为./.ccache（与工作流缓存路径一致）
sed -i '/^CONFIG_DEVEL=/d;/^CONFIG_CCACHE=/d' .config
echo 'CONFIG_DEVEL=y' >> .config
echo 'CONFIG_CCACHE=y' >> .config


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

#确保package/custom目录存在：git_svn的"mv 目标 ../package/custom/"在目录不存在时会退化成改名，
#首个移入的包（lua为ophub的luci-app-amlogic）会占据package/custom根目录，其luci.mk按目录名
#生成幽灵翻译包luci-i18n-custom-zh-cn，与config选装的luci-i18n-amlogic-zh-cn冲突（amlogic.zh-cn.lmo）
mkdir -p package/custom


##########固件配置修改#########
# 修改默认IP
sed -i 's/192.168.1.1/192.168.123.2/g' package/base-files/files/bin/config_generate

# web登陆密码从password修改为空
#sed -i 's/$1$V4UetPzk$CYXluq4wUazHjmCDBCqXF.//g' openwrt/package/lean/default-settings/files/zzz-default-settings

#固件版本号添加个人标识和日期
#sed -i "s/DISTRIB_DESCRIPTION='OpenWrt '/DISTRIB_DESCRIPTION='FICHEN(\$\(TZ=UTC-8 date +%Y-%m-%d\))@OpenWrt '/g" package/lean/default-settings/files/zzz-default-settings

#编译的固件文件名添加日期
#sed -i 's/IMG_PREFIX:=$(VERSION_DIST_SANITIZED)/IMG_PREFIX:=$(shell TZ=UTC-8 date "+%Y%m%d-%H%M")-$(VERSION_DIST_SANITIZED)/g' include/image.mk


#修改主机名
#sed -i "s/hostname='OpenWrt'/hostname='phicomm-N1'/g" package/base-files/files/bin/config_generate

#禁用nginx，启用uhttpd
[ -e package/lean/default-settings/files/zzz-default-settings ] && sed -i '/exit 0/i /etc/init.d/nginx disable' package/lean/default-settings/files/zzz-default-settings
[ -e package/lean/default-settings/files/zzz-default-settings ] && sed -i '/exit 0/i /etc/init.d/nginx stop' package/lean/default-settings/files/zzz-default-settings
[ -e package/lean/default-settings/files/zzz-default-settings ] && sed -i '/exit 0/i /etc/init.d/uhttpd enable' package/lean/default-settings/files/zzz-default-settings
[ -e package/lean/default-settings/files/zzz-default-settings ] && sed -i '/exit 0/i /etc/init.d/uhttpd start' package/lean/default-settings/files/zzz-default-settings

#添加关机选项（https://github.com/sirpdboy/luci-app-poweroffdevice）
curl -fsSL  https://raw.githubusercontent.com/sirpdboy/other/master/patch/poweroff/poweroff.htm > ./feeds/luci/modules/luci-mod-admin-full/luasrc/view/admin_system/poweroff.htm 
curl -fsSL  https://raw.githubusercontent.com/sirpdboy/other/master/patch/poweroff/system.lua > ./feeds/luci/modules/luci-mod-admin-full/luasrc/controller/admin/system.lua
##########固件主题添加&修改#########

#更换lede源码中自带argon主题和design主题
rm -rf feeds/luci/themes/luci-theme-argon && git clone -b 18.06 https://github.com/jerrykuku/luci-theme-argon.git feeds/luci/themes/luci-theme-argon
#[ -e package/lean/default-settings/files/zzz-default-settings ] && rm -rf feeds/luci/themes/luci-theme-design && git_sparse_clone main "https://github.com/fichenx/packages" "temp" luci-theme-design && mv -n luci-theme-design feeds/luci/themes/luci-theme-design
#[ -e package/lean/default-settings/files/zzz-default-settings ] && rm -rf feeds/luci/applications/luci-app-design-config && git_sparse_clone main "https://github.com/fichenx/packages" "temp" luci-app-design-config && mv -n luci-theme-design feeds/luci/applications/luci-app-design-config

#####design主题导航栏设置######
#sed -i 's/shadowsocksr/openclash/g' feeds/fichenx/luci-theme-design/luasrc/view/themes/design/header.htm
#sed -i 's|/cgi-bin/luci/admin/system/admin|/cgi-bin/luci/admin/docker/containers|g' feeds/fichenx/luci-theme-design/luasrc/view/themes/design/header.htm
sed -i 's|/cgi-bin/luci/admin/system/admin|/cgi-bin/luci/admin/docker/containers|g' feeds/luci/themes/luci-theme-design/luasrc/view/themes/design/header.htm
#sed -i 's/ssr.png/openclash.png/g' feeds/fichenx/luci-theme-design/luasrc/view/themes/design/header.htm

#修改默认主题
sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/luci/themes/luci-theme-argon/root/etc/uci-defaults/30_luci-theme-argon
sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/luci/themes/luci-theme-argon-mod/root/etc/uci-defaults/90_luci-theme-argon
sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/luci/themes/luci-theme-bootstrap/root/etc/uci-defaults/30_luci-theme-bootstrap
sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/luci/themes/luci-theme-material/root/etc/uci-defaults/30_luci-theme-material
sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/luci/themes/luci-theme-netgear/root/etc/uci-defaults/30_luci-theme-netgear
sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' feeds/fichenx/luci-theme-opentomcat/files/30_luci-theme-opentomcat
sed -i 's|set luci.main.mediaurlbase|#set luci.main.mediaurlbase|g' package/luci-theme-opentomcat/files/30_luci-theme-opentomcat

sed -i 's/luci-theme-bootstrap/luci-theme-design/g' feeds/luci/collections/luci/Makefile
sed -i 's/luci-theme-bootstrap/luci-theme-design/g' feeds/luci/collections/luci-light/Makefile
sed -i 's/luci-theme-bootstrap/luci-theme-design/g' feeds/luci/collections/luci-nginx/Makefile
sed -i 's/luci-theme-bootstrap/luci-theme-design/g' feeds/luci/collections/luci-ssl-nginx/Makefile

sed -i 's/luci-theme-argon/luci-theme-design/g' feeds/luci/collections/luci/Makefile
sed -i 's/luci-theme-argon/luci-theme-design/g' feeds/luci/collections/luci-light/Makefile
sed -i 's/luci-theme-argon/luci-theme-design/g' feeds/luci/collections/luci-nginx/Makefile
sed -i 's/luci-theme-argon/luci-theme-design/g' feeds/luci/collections/luci-ssl-nginx/Makefile

##########添加&修改插件#########

# 晶晨宝盒
#sed -i "s|https.*/amlogic-s9xxx-openwrt|https://github.com/breakingbadboy/OpenWrt|g" package/luci-app-amlogic/root/etc/config/amlogic
#sed -i "s|http.*/library|https://github.com/breakingbadboy/OpenWrt/opt/kernel|g" package/luci-app-amlogic/root/etc/config/amlogic
#sed -i "s|s9xxx_lede|ARMv8|g" package/luci-app-amlogic/root/etc/config/amlogic
#sed -i "s|.img.gz|..OPENWRT_SUFFIX|g" package/luci-app-amlogic/root/etc/config/amlogic
rm -rf package/custom/luci-app-amlogic
git_svn lua https://github.com/ophub/luci-app-amlogic luci-app-amlogic
sed -i "s|https.*/OpenWrt|https://github.com/fichenx/Actions-OpenWrt|g" package/luci-app-amlogic/root/etc/config/amlogic
sed -i "s|opt/kernel|https://github.com/breakingbadboy/OpenWrt/releases/tag/kernel_stable|g" package/luci-app-amlogic/root/etc/config/amlogic
sed -i "s|ARMv8|ARMv8(lede_lua)|g" package/luci-app-amlogic/root/etc/config/amlogic
#sed -i "s|.img.gz|..OPENWRT_SUFFIX|g" package/luci-app-amlogic/root/etc/config/amlogic

sed -i "s|https.*/OpenWrt|https://github.com/fichenx/Actions-OpenWrt|g" feeds/fichenx/luci-app-amlogic/root/etc/config/amlogic
sed -i "s|opt/kernel|https://github.com/breakingbadboy/OpenWrt/releases/tag/kernel_stable|g" feeds/fichenx/luci-app-amlogic/root/etc/config/amlogic
sed -i "s|ARMv8|ARMv8(lede_lua)|g" feeds/fichenx/luci-app-amlogic/root/etc/config/amlogic
#sed -i "s|.img.gz|..OPENWRT_SUFFIX|g" package/luci-app-amlogic/root/etc/config/amlogic



#nps（修改nps源为yisier）
rm -rf feeds/packages/net/nps
git_sparse_clone master https://github.com/immortalwrt/packages net/nps && mv -n nps feeds/packages/net/nps
#cp -rf $GITHUB_WORKSPACE/res/nps feeds/packages/net/nps
#sed -i 's/PKG_SOURCE_URL:=.*/PKG_SOURCE_URL:=https:\/\/codeload.github.com\/yisier\/nps\/tar.gz\/v$(PKG_VERSION)?/g' feeds/packages/net/nps/Makefile
#sed -i 's/PKG_VERSION:=.*/PKG_VERSION:=0.26.18/g' feeds/packages/net/nps/Makefile
#sed -i 's/PKG_HASH:=.*/PKG_HASH:=29da044262071a1fa53ce7169c6427ee4f12fc0ada60ef7fb52fabfd165afe91/g' feeds/packages/net/nps/Makefile
#luci-app-nps（修改nps服务器允许域名）
sed -i 's/^server.datatype = "ipaddr"/--server.datatype = "ipaddr"/g' feeds/luci/applications/luci-app-nps/luasrc/model/cbi/nps.lua
sed -i 's/Must an IPv4 address/IPv4 address or domain name/g' feeds/luci/applications/luci-app-nps/luasrc/model/cbi/nps.lua
sed -i 's/Must an IPv4 address/IPv4 address or domain name/g' feeds/luci/applications/luci-app-nps/po/zh-cn/nps.po
sed -i 's/必须是 IPv4 地址/IPv4 地址或域名/g' feeds/luci/applications/luci-app-nps/po/zh-cn/nps.po



#luci-app-serverchan
rm -rf feeds/luci/applications/luci-app-serverchan
#cp -af feeds/fichenx/luci-app-serverchan feeds/luci/applications/luci-app-serverchan
git clone -b openwrt-18.06 https://github.com/tty228/luci-app-wechatpush package/custom2/luci-app-serverchan

#luci-app-bypass
#git_sparse_clone master "https://github.com/kiddin9/openwrt-packages" "kiddin9" luci-app-bypass && mv -n luci-app-bypass package/luci-app-bypass
git_svn main https://github.com/fichenx/packages luci-app-bypass

#luci-app-npc
git_svn master https://github.com/Hyy2001X/AutoBuild-Packages luci-app-npc

#使用官方最新samba4
#sed -i 's/PKG_VERSION:=.*/PKG_VERSION:=4.19.4/g' feeds/packages/net/samba4/Makefile
#sed -i 's/PKG_HASH:=.*/PKG_HASH:=4026d93b866db198c8ca1685b0f5d52793f65c6e63cb364163af661fdff0968c/g' feeds/packages/net/samba4/Makefile
rm -rf feeds/packages/net/samba4
rm -rf feeds/packages/lang/perl
git_sparse_clone master https://github.com/openwrt/packages net/samba4 && mv -n samba4 feeds/packages/net/samba4
git_sparse_clone master https://github.com/openwrt/packages lang/perl && mv -n perl feeds/packages/lang/perl
#替换libsodium为openwrt官方1.0.22版，修复lede源自带的1.0.18在GCC14/-std=gnu23下
#TLS宏被误定义为thread_local，导致randombytes_internal_random.c报错:
#<command-line>: error: unknown type name 'thread_local'（1.0.22已修正该TLS检测）
rm -rf feeds/packages/libs/libsodium
git_sparse_clone master https://github.com/openwrt/packages libs/libsodium && mv -n libsodium feeds/packages/libs/libsodium
#替换gnutls为openwrt官方3.8.10版，修复lede源自带3.8.3在gettext 0.24时代的编译错误:
#构建时autopoint --force会用新版gnulib宏刷新gnutls的m4(config.h不再包含<stdbool.h>),
#而实际编译仍用默认-std=gnu17,导致 gl/basename-lgpl.c: error: unknown type name 'bool'
rm -rf feeds/packages/libs/gnutls
git_sparse_clone master https://github.com/openwrt/packages libs/gnutls && mv -n gnutls feeds/packages/libs/gnutls
#替换libcgroup为openwrt官方版：coolsnowwolf源缺010-strerror.patch，musl下strerror_r是XSI版
#(返回int)，api.c的cgroup_strerror返回const char*，GCC14把return strerror_r(...)的int→指针
#转换当错误(api.c:3336 returning 'int' from 'const char *')；openwrt包带010-strerror.patch
#(检测STRERROR_R_CHAR_P，musl走XSI分支返回errtext)修复
rm -rf feeds/packages/libs/libcgroup
git_sparse_clone master https://github.com/openwrt/packages libs/libcgroup && mv -n libcgroup feeds/packages/libs/libcgroup
#修复n2n 3.0在GCC14下的编译错误:CMake已开启HAVE_ZSTD但源码未包含<zstd.h>,
#GCC14把隐式函数声明升级为错误(src/edge_utils.c: implicit declaration of function 'ZSTD_compress')
sed -i 's|^include \$(INCLUDE_DIR)/package.mk$|TARGET_CFLAGS += -include zstd.h\ninclude $(INCLUDE_DIR)/package.mk|' feeds/packages/net/n2n/Makefile

#更换msd_lite为最新版（immortalwrt源）
[ -e package/lean/default-settings/files/zzz-default-settings ] && rm -rf feeds/packages/net/msd_lite
[ -e package/lean/default-settings/files/zzz-default-settings ] && git_sparse_clone master https://github.com/immortalwrt/packages net/msd_lite && mv -n msd_lite feeds/packages/net/msd_lite
#更换msd_lite源为修改版（可以反向代理）
#sed -i 's|PKG_SOURCE_URL:=.*|PKG_SOURCE_URL:=https://github.com/fichenx/msd_lite.git|g'  feeds/packages/net/msd_lite/Makefile
#sed -i 's|PKG_SOURCE_DATE:=.*|PKG_SOURCE_DATE:=2024-12-16|g'  feeds/packages/net/msd_lite/Makefile
#sed -i 's|PKG_SOURCE_VERSION:=.*|PKG_SOURCE_VERSION:=983f5c07527b0c87a6494db49eade57da3c516bf|g'  feeds/packages/net/msd_lite/Makefile
#sed -i 's|PKG_MIRROR_HASH:=.*|PKG_MIRROR_HASH:=11039120524d97a23ebf57f4ac494464cff6dd07a843c0b968ef818920361965|g'  feeds/packages/net/msd_lite/Makefile



# 替换自带watchcat为https://github.com/gngpp/luci-app-watchcat-plus
rm -rf feeds/packages/utils/watchcat
#git_svn master https://github.com/openwrt/packages utils/watchcat
git_sparse_clone master https://github.com/openwrt/packages utils/watchcat && mv -n watchcat feeds/packages/utils/watchcat
git_svn main https://github.com/fichenx/packages luci-app-watchcat-plus

#删除lede自带uwsgi
rm -rf feeds/packages/net/uwsgi
#git_svn openwrt-23.05 https://github.com/openwrt/packages net/uwsgi
git_sparse_clone openwrt-23.05 https://github.com/openwrt/packages net/uwsgi && mv -n uwsgi feeds/packages/net/uwsgi

#更换miniupnpd为最新版（immortalwrt源）
[ -e package/lean/default-settings/files/zzz-default-settings ] && rm -rf feeds/packages/net/miniupnpd
[ -e package/lean/default-settings/files/zzz-default-settings ] && git_svn master https://github.com/immortalwrt/packages net/miniupnpd
#immortalwrt合并官方源（dd29469e，2026-10-16）升级miniupnpd至2.3.11后，本地补丁未同步：
#020/030已被上游源码吸收（重复打入hunks FAILED）、040-improve-logging因2.3.11重构main()
#上下文漂移4/12 hunks FAILED（内容均为日志文案润色，无功能差异，immortalwrt PR #2001
#的处理即删020/030+刷新040）。此处删除020/030/040（rm -f幂等）；
#待PR #2001合并master后，可移除040的删除以恢复日志增强（900-format-xml与2.3.11兼容保留）
rm -f package/custom/miniupnpd/patches/020-descr-filter-fix.patch package/custom/miniupnpd/patches/030-allow-private-fix.patch package/custom/miniupnpd/patches/040-improve-logging.patch

#lede master 0185dc58（2026-10-26）内核6.18.55→6.18.58，include/linux/skbuff.h在
#unreadable:1后新增__u8 tc_depth:2，导致hack-6.18/953-net-patch-linux-kernel-to-support-
#shortcut-fe.patch的skbuff.h hunk上下文失配（Hunk #1 FAILED at 1030），target/linux中断
#本仓库未启用shortcut-fe（无CONFIG_SHORTCUT_FE/kmod-shortcut-fe），删除该补丁无影响；（rm -f幂等）
rm -f target/linux/generic/hack-6.18/953-net-patch-linux-kernel-to-support-shortcut-fe.patch

#替换luci-app-socat为https://github.com/chenmozhijin/luci-app-socat
rm -rf feeds/luci/applications/luci-app-socat
git_svn main https://github.com/chenmozhijin/luci-app-socat luci-app-socat

#更换luci-app-ikoolproxy为3.8.5-8
#git_svn ipk https://github.com/ilxp/luci-app-ikoolproxy luci-app-ikoolproxy koolproxy
git clone -b main https://github.com/ilxp/luci-app-ikoolproxy.git package/custom2/luci-app-ikoolproxy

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

    local makefile_path="feeds/packages/net/lucky/Makefile"
    if [ ! -f "$makefile_path" ]; then
        echo "Warning: lucky Makefile not found. Skipping." >&2
        return 0
    fi

    echo "正在更新 lucky Makefile..."
    # 版本号对齐：上游 PKG_VERSION 长期滞后（如 2.27.2），与替换进来的二进制版本不符
    if grep -q '^PKG_VERSION:=' "$makefile_path"; then
        sed -i "s/^PKG_VERSION:=.*/PKG_VERSION:=$version/" "$makefile_path"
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

#替换luci-app-timecontrol为gaobin89/luci-app-timecontrol
rm -rf feeds/luci/applications/luci-app-timecontrol
git clone --depth 1 -b lua https://github.com/gaobin89/luci-app-timecontrol feeds/luci/applications/luci-app-timecontrol


#升级feeds/packages/net/smartdns
rm -rf feeds/packages/net/smartdns
git_sparse_clone main https://github.com/fichenx/openwrt-package smartdns && mv -n smartdns feeds/packages/net/smartdns
#强制smartdns单线程编译
sed -i 's/^PKG_BUILD_PARALLEL:=1/PKG_BUILD_PARALLEL:=0/' feeds/packages/net/smartdns/Makefile

#修改应用位置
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

#删除fichenx feed中的dockerd、docker及依赖containerd、runc，使用packages feed(coolsnowwolf)默认版本
rm -rf feeds/fichenx/dockerd feeds/fichenx/docker feeds/fichenx/containerd feeds/fichenx/runc


#########修复编译错误#########

#修复odhcpd编译错误：GCC12对dhcpv6-ia.c的maybe-uninitialized误报被-Werror提升为错误
#error: '*(__int128 unsigned *)(&first_key[0])' may be used uninitialized
mkdir -p package/network/services/odhcpd/patches
cp -fv $GITHUB_WORKSPACE/res/patch/odhcpd/001-fix-gcc12-maybe-uninitialized-first_key.patch package/network/services/odhcpd/patches/

#修复icu编译错误：coolsnowwolf feed的icu72.1旧configure不兼容ccache包装的CC，
#误把ccache识别为clang后编译器链接测试失败（C compiler cannot create executables），
#参照openwrt官方icu新版Makefile，对icu目标侧configure改用不带ccache的编译器（幂等）
sed -i 's|CC="$(TARGET_CC)"|CC="$(TARGET_CC_NOCACHE)"|;s|CXX="$(TARGET_CXX)"|CXX="$(TARGET_CXX_NOCACHE)"|' feeds/packages/libs/icu/Makefile

#修复vim-fuller打包失败：coolsnowwolf feed的vim8.2 Makefile中，生成runtime目录的
#Build/Compile/vim-runtime被CONFIG_PACKAGE_vim-runtime/vim-help条件守卫，而vim-fuller/
#install的$(CP)依赖该目录；只选vim-fuller时目录未生成，报cannot stat .../vim82。
#将守卫改为恒真，使runtime无条件生成（不选vim-runtime包则不打入固件，幂等）
sed -i 's|ifneq ($(CONFIG_PACKAGE_vim-runtime)$(CONFIG_PACKAGE_vim-help),)|ifeq (y,y)|' feeds/packages/utils/vim/Makefile

#修复luci-app-upnp依赖失败：coolsnowwolf/luci master的luci-app-upnp依赖裸名miniupnpd，
#但coolsnowwolf packages feed与immortalwrt源均只提供miniupnpd-nftables/iptables变体；
#lua版防火墙为iptables版firewall（rootfs安装firewall而非firewall4），
#故固定改用iptables变体依赖；仅改依赖行，不切换luci分支（幂等）
sed -i 's|^LUCI_DEPENDS:=+miniupnpd$|LUCI_DEPENDS:=+miniupnpd-iptables|' feeds/luci/applications/luci-app-upnp/Makefile

#取消编译libnetwork，防止出现冲突：
# * check_data_file_clashes: Package libnetwork wants to install file /workdir/openwrt/build_dir/target-aarch64_generic_musl/root-armvirt/usr/bin/docker-proxy
#         But that file is already provided by package  * dockerd 
# * opkg_install_cmd: Cannot install package libnetwork.
sed -i 's|CONFIG_PACKAGE_libnetwork=y|# CONFIG_PACKAGE_libnetwork is not set|g' .config

#lua版取消编译rtp2httpd：
sed -i '/CONFIG_PACKAGE_luci-app-rtp2httpd=y/d' .config
sed -i '/CONFIG_PACKAGE_luci-i18n-rtp2httpd-en=y/d' .config
sed -i '/CONFIG_PACKAGE_luci-i18n-rtp2httpd-zh-cn=y/d' .config
sed -i '/CONFIG_PACKAGE_rtp2httpd=y/d' .config

# NaïveProxy
rm -rf package/naiveproxy
git_sparse_clone main https://github.com/fichenx/openwrt-package naiveproxy && mv -n naiveproxy package/naiveproxy

#修复GCC14把隐式声明/指针类型等老代码诊断默认判错导致的编译失败（lsof / less / lrzsz / lua-openssl 等）
#GCC14 起 implicit-function-declaration、implicit-int、int-conversion、incompatible-pointer-types、
#return-mismatch 默认判为 error（这些在 GCC13 及更早都只是 warning）：
#  - lsof 4.94: dproc.c 调用 enter_evtfdinfo() 处无可见原型（implicit-function-declaration）
#  - less 563: configure 探测 terminfo 的 AC_TRY_LINK 测试程序不含头文件（implicit-function-declaration）
#  - lrzsz 0.12.21: 1999年 autoconf 2.13 编译器自检 main(){return(0);}（implicit-int）
#  - lua-openssl: src/ocsp.c 给 PEM_ASN1_read_bio 传不兼容指针（incompatible-pointer-types）
#实测往单个包的 Makefile 末尾追加 TARGET_CFLAGS 不生效（构建日志里 GCC 命令行没有该标志），
#故直接在LEDE全局 rules.mk 的 TARGET_CFLAGS 定义行后插入降级标志，一次覆盖全部目标包；
#只把上述诊断从 error 降为 warning，不影响其它 -Werror 检查（幂等）
if [ -f rules.mk ] && ! grep -q 'gcc14-implicit' rules.mk; then
  sed -i 's|^TARGET_CFLAGS:=.*$|&\n#gcc14-implicit\nTARGET_CFLAGS += -Wno-error=implicit-function-declaration -Wno-error=implicit-int -Wno-error=int-conversion -Wno-error=incompatible-pointer-types -Wno-error=return-mismatch|' rules.mk
fi
echo "GCC14 隐式声明降级标志:"
grep -n 'gcc14-implicit\|Wno-error=implicit' rules.mk | sed 's/^/  /'

#修复lvm2在GCC14下的编译失败：coolsnowwolf 自带 2.03.17，device/device_id.c 调用
#basename() 没 include libgen.h，GCC14 报 implicit declaration + int-conversion；
#且 lvm2 自身 make.tmpl 会忽略包 Makefile 传入的 CFLAGS，逐包追加标志不生效。
#直接替换为 OpenWrt 官方最新版（2.03.44，自带 0001-include-libgen.h-for-basename.patch）
rm -rf feeds/packages/utils/lvm2
git_sparse_clone master https://github.com/openwrt/packages utils/lvm2 && mv -n lvm2 feeds/packages/utils/lvm2

#兼容内核 6.18.66 与 mac80211/backports 6.18.39 的 API 不匹配：
#内核把 wireless_nlevent_flush() 改成接收 struct net*（netns 支持），而 backports 的
#net/wireless/core.c 仍按无参调用，报 "too few arguments to function 'wireless_nlevent_flush'"。
#注意：包 Makefile 末尾追加的赋值/hook 不会被采用——BuildPackage/KernelPackage 在
#$(eval ...) 时就把 recipe 展开定型，所以必须插到 include package.mk 之后、eval 之前
if [ -f package/kernel/mac80211/Makefile ] && ! grep -q 'wireless_nlevent_compat' package/kernel/mac80211/Makefile; then
  {
    echo '#kernel-6.18.66-compat'
    echo 'define wireless_nlevent_compat'
    printf '\t%s\n' '$(SED) "s|wireless_nlevent_flush();|wireless_nlevent_flush(dev_net(dev));|" $(PKG_BUILD_DIR)/net/wireless/core.c'
    echo 'endef'
    echo 'Hooks/Prepare/Post += wireless_nlevent_compat'
  } > /tmp/mac80211_compat.mk
  sed -i '/^include \$(INCLUDE_DIR)\/package\.mk$/r /tmp/mac80211_compat.mk' package/kernel/mac80211/Makefile
  grep -q 'wireless_nlevent_compat' package/kernel/mac80211/Makefile || echo "WARNING: mac80211 兼容 hook 插入失败"
fi

echo "========================="
echo " 自定义(fichen) 配置完成……"
