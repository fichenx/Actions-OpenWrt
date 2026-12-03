#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Carbon 主题外网 IP 显示修复（构建期补丁）。

问题：carbon 概览的「外网 IP / 外网 IPv6」读的是“带默认路由的上行接口地址”，
在旁路由（无 wan，默认路由走 lan）场景下回退成局域网地址，与「局域网 IP」重复；
IPv6 也只显示本机接口地址且被 CSS 截断。

修复：
1. 新增只读 RPC luci.carbon_wanip：用国内直连接口探测真实公网 IPv4/IPv6，
   带 120 秒缓存和文件锁，避免频繁请求。
2. 把 luci.carbon_wanip 加入主题已授权的 ACL（luci-theme-carbon），登录会话即有权限。
3. menu-carbon.js：增加 publicIp 数据源，失败时静默回退为 null，不影响其它卡片。
4. carbon.js：概览卡片优先展示外网探测地址；C.wanIPv6 优先全局单播(2000::/3)、排除 ULA。
5. carbon.css：IPv6 不再按 22ch 截断，允许按需换行，保证完整显示。

幂等：已应用过的标记不会重复插入；某一步失败只打印警告，不阻断固件编译。
"""

import os
import sys
import json
import stat

RPC_PLUGIN = r'''#!/bin/sh
# Carbon theme: probe the real public IPv4 / IPv6 seen from the WAN.
# Read-only. 120 s on-disk cache + flock, so concurrent dashboard refreshes
# collapse into a single outbound request. Failures fall back to the empty
# reply, letting the theme show the (possibly LAN) interface address instead.
. /usr/share/libubox/jshn.sh
umask 077

cache=/tmp/carbon-wanip.json
lock=/tmp/carbon-wanip.lock
ttl=120

# $1 = url  $2 = 4|6  -> echoes a validated address or nothing
probe() {
	out=$(curl -"$2" -s --max-time 5 "$1" 2>/dev/null) || return 0
	if [ "$2" = 4 ]; then
		ip=$(printf '%s\n' "$out" | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' | head -n 1)
		[ -n "$ip" ] || return 0
		# validate octets
		oldIFS=$IFS; IFS=.; set -- $ip; IFS=$oldIFS
		[ "$#" = 4 ] || { ip=''; return 0; }
		for o in "$@"; do case "$o" in ''|*[!0-9]*) ip=''; return 0;; esac; [ "$o" -le 255 ] || { ip=''; return 0; }; done
	else
		ip=$(printf '%s\n' "$out" | grep -oE '([0-9a-fA-F]{1,4}:){2,7}[0-9a-fA-F]{1,4}' | head -n 1)
	fi
	printf '%s\n' "$ip"
}

fetch() {
	v4=$(probe https://myip.ipip.net 4)
	[ -n "$v4" ] || v4=$(probe https://ip.3322.net 4)
	v6=$(probe https://myip.ipip.net 6)
	[ -n "$v6" ] || v6=$(probe https://ip.3322.net 6)
	{
		json_init
		[ -n "$v4" ] && json_add_string ipv4 "$v4"
		[ -n "$v6" ] && json_add_string ipv6 "$v6"
		json_dump
	} > "$cache.new"
	mv -f "$cache.new" "$cache"
}

get_reply() {
	# serve fresh cache without taking the lock
	if [ -f "$cache" ]; then
		age=$(( $(date +%s) - $(stat -c %Y "$cache" 2>/dev/null || echo 0) ))
		if [ "$age" -lt "$ttl" ]; then
			cat "$cache"; return 0
		fi
	fi
	# refresh under lock; another process may already have refreshed while we waited
	(
		exec 9>"$lock"
		flock -w 8 9 || exit 0
		if [ -f "$cache" ]; then
			age=$(( $(date +%s) - $(stat -c %Y "$cache" 2>/dev/null || echo 0) ))
			[ "$age" -lt "$ttl" ] && { cat "$cache"; exit 0; }
		fi
		fetch
		[ -f "$cache" ] && cat "$cache" || echo '{}'
	)
}

case "$1" in
	list) printf '%s\n' '{"get":{}}' ;;
	call)
		input=$(cat)
		case "$2" in
			get) get_reply ;;
			*) json_init; json_add_string error invalid; json_dump ;;
		esac
		;;
	*) exit 1 ;;
esac
'''

ACL_PATCH_MARKER = '"luci.carbon_wanip"'


def write_file(path, content, mode=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(content)
    if mode is not None:
        os.chmod(path, mode)
    return True


def replace_once(text, old, new, label):
    if new in text:
        return text, 'skip'
    n = text.count(old)
    if n == 0:
        return text, 'miss'
    if n > 1:
        return text, 'multi'
    return text.replace(old, new, 1), 'ok'


def main():
    if len(sys.argv) < 2:
        print('用法: patch-carbon-theme.py <carbon 包目录>', file=sys.stderr)
        sys.exit(2)
    pkg = sys.argv[1]
    status = {}

    # 1. RPC 插件
    rpc_rel = 'root/usr/libexec/rpcd/luci.carbon_wanip'
    status['rpc'] = 'ok' if write_file(
        os.path.join(pkg, rpc_rel),
        RPC_PLUGIN,
        mode=0o755,
    ) else 'fail'

    # 2. ACL：把 luci.carbon_wanip 并入主题已授权的 read 权限
    acl_path = os.path.join(pkg, 'root/usr/share/rpcd/acl.d/luci-theme-carbon.json')
    try:
        with open(acl_path, encoding='utf-8') as f:
            acl = f.read()
        if ACL_PATCH_MARKER in acl:
            status['acl'] = 'skip'
        else:
            acl, st = replace_once(
                acl,
                '\t\t\t\t"luci.carbon_topology": [ "wired", "routes" ],\n',
                '\t\t\t\t"luci.carbon_topology": [ "wired", "routes" ],\n'
                '\t\t\t\t"luci.carbon_wanip": [ "get" ],\n',
                'acl',
            )
            if st == 'ok':
                with open(acl_path, 'w', encoding='utf-8', newline='\n') as f:
                    f.write(acl)
                json.loads(acl)  # 校验仍是合法 JSON
            status['acl'] = st
    except Exception as e:
        status['acl'] = 'fail:%s' % e

    # 3. menu-carbon.js：声明 RPC + 增加 publicIp 数据源
    menu_path = os.path.join(pkg, 'htdocs/luci-static/resources/menu-carbon.js')
    try:
        with open(menu_path, encoding='utf-8') as f:
            menu = f.read()
        menu, s1 = replace_once(
            menu,
            "const callHostHints = rpc.declare({ object: 'luci-rpc', method: 'getHostHints', expect: { '': {} } });\n",
            "const callHostHints = rpc.declare({ object: 'luci-rpc', method: 'getHostHints', expect: { '': {} } });\n"
            "const callWanIp = rpc.declare({ object: 'luci.carbon_wanip', method: 'get', expect: { '': {} }, reject: true });\n",
            'menu-rpc',
        )
        menu, s2 = replace_once(
            menu,
            "\tinterfaces: () => callIfaces().then((r) => (Array.isArray(r) && r.length) ? r : null),\n",
            "\tinterfaces: () => callIfaces().then((r) => (Array.isArray(r) && r.length) ? r : null),\n"
            "\t/* 外网探测地址（RPC 不可用时静默回退，不影响其它卡片） */\n"
            "\tpublicIp: () => callWanIp().then((r) => (r && (r.ipv4 || r.ipv6)) ? r : null).catch(() => null),\n",
            'menu-provider',
        )
        if s1 == 'ok' or s2 == 'ok':
            with open(menu_path, 'w', encoding='utf-8', newline='\n') as f:
                f.write(menu)
        status['menu'] = 'rpc=%s provider=%s' % (s1, s2)
    except Exception as e:
        status['menu'] = 'fail:%s' % e

    # 4. carbon.js
    js_path = os.path.join(pkg, 'htdocs/luci-static/carbon/carbon.js')
    try:
        with open(js_path, encoding='utf-8') as f:
            js = f.read()

        # 4a. C.wanIPv6：优先全局单播 2000::/3，排除 ULA fc00::/7 与链路本地 fe80::
        js, sa = replace_once(
            js,
            "\t\t\tconst a = addrs.find((x) => x && x.address && !/^fe80:/i.test(x.address));\n",
            "\t\t\t/* prefer global unicast (2000::/3); skip ULA (fc00::/7) and link-local */\n"
            "\t\t\tconst v6scope = (a) => {\n"
            "\t\t\t\tif (!a || !a.address) return -1;\n"
            "\t\t\t\tconst m = /^([0-9a-f]{1,4})/i.exec(a.address);\n"
            "\t\t\t\tif (!m) return 0;\n"
            "\t\t\t\tconst n = parseInt(m[1], 16);\n"
            "\t\t\t\tif (n >= 0x2000 && n < 0x4000) return 2; /* global unicast */\n"
            "\t\t\t\tif (n >= 0xfc00 && n < 0xfe00) return -1; /* ULA: skip */\n"
            "\t\t\t\tif (n >= 0xfe80 && n < 0xfec0) return -1; /* link-local: skip */\n"
            "\t\t\t\treturn 1;\n"
            "\t\t\t};\n"
            "\t\t\tlet a = null;\n"
            "\t\t\tfor (const want of [2, 1]) {\n"
            "\t\t\t\ta = addrs.find((x) => v6scope(x) === want);\n"
            "\t\t\t\tif (a) break;\n"
            "\t\t\t}\n",
            'js-wanIPv6',
        )

        # 4b. paintHeroNet：hero 渲染后用探测到的公网地址覆盖 WAN IP / IPv6
        hero_anchor = (
            "\t\t\t\tview.hero.wan6.title = v6 ? v6.address + (v6.mask ? '/' + v6.mask : '') : '';\n"
            "\t\t\t}\n"
        )
        hero_extra = (
            "\t\t\t\tview.hero.wan6.title = v6 ? v6.address + (v6.mask ? '/' + v6.mask : '') : '';\n"
            "\t\t\t\t/* 优先展示外网探测到的真实公网地址（120s 节流，失败回退为上方接口地址） */\n"
            "\t\t\t\tif (typeof P.publicIp === 'function' && Date.now() >= (st.pubIpNext || 0)) {\n"
            "\t\t\t\t\tst.pubIpNext = Date.now() + 120000;\n"
            "\t\t\t\t\tsafe(P.publicIp).then((r) => {\n"
            "\t\t\t\t\t\tif (!r || !view.hero) return;\n"
            "\t\t\t\t\t\tif (r.ipv4) { view.hero.wan.textContent = r.ipv4; view.hero.wan.title = r.ipv4; }\n"
            "\t\t\t\t\t\tif (r.ipv6) { view.hero.wan6.textContent = r.ipv6; view.hero.wan6.title = r.ipv6; view.hero.wan6Item.classList.remove('hidden'); }\n"
            "\t\t\t\t\t});\n"
            "\t\t\t\t}\n"
            "\t\t\t}\n"
        )
        js, sh = replace_once(js, hero_anchor, hero_extra, 'js-hero')

        if sa == 'ok' or sh == 'ok':
            with open(js_path, 'w', encoding='utf-8', newline='\n') as f:
                f.write(js)
        status['js'] = 'wanIPv6=%s hero=%s' % (sa, sh)
    except Exception as e:
        status['js'] = 'fail:%s' % e

    # 5. carbon.css：IPv6 不再截断
    css_path = os.path.join(pkg, 'htdocs/luci-static/carbon/carbon.css')
    try:
        with open(css_path, encoding='utf-8') as f:
            css = f.read()
        css, sc = replace_once(
            css,
            '.cb-meta-val.cb-ip6 { display: block; max-width: 22ch; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }',
            '.cb-meta-val.cb-ip6 { display: block; max-width: none; overflow-wrap: anywhere; white-space: normal; }',
            'css',
        )
        if sc == 'ok':
            with open(css_path, 'w', encoding='utf-8', newline='\n') as f:
                f.write(css)
        status['css'] = sc
    except Exception as e:
        status['css'] = 'fail:%s' % e

    print('carbon 主题外网IP补丁: ' + ' | '.join('%s=%s' % (k, v) for k, v in status.items()))
    # 不返回非零：某步失败也不阻断固件编译
    sys.exit(0)


if __name__ == '__main__':
    main()
