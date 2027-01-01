#!/usr/bin/env bash
apply_passwall_smartdns_patches() {
    local package_dir="$(get_custom_feed_worktree_dir)/luci-app-passwall"
    local patch_files=(
        "$ASSET_DIR/patches/passwall-smartdns-custom-conf.patch"
        "$ASSET_DIR/patches/passwall-smartdns-ui-cleanup.patch"
        "$ASSET_DIR/patches/passwall-smartdns-runtime.patch"
        "$ASSET_DIR/patches/passwall-smartdns-loop-guard.patch"
    )
    local patch_file

    if [ ! -d "$package_dir" ]; then
        echo "错误：未找到 luci-app-passwall 源码目录：$package_dir" >&2
        return 1
    fi

    local applied_count=0 skipped_count=0

    # luci-app-passwall 上游几乎每日改动（log_i18n、get_new_port 带协议参数等），
    # 自定义补丁会周期性失配。此处改为「能打则打、打不上只告警」：
    # 构建不再因补丁失配中断，仅回退为上游默认的独立 SmartDNS 行为。
    for patch_file in "${patch_files[@]}"; do
        if [ ! -f "$patch_file" ]; then
            echo "错误：未找到 Passwall patch：$patch_file" >&2
            return 1
        fi
        # 反向 dry-run 可应用说明补丁已在源码中生效，无需重复打。
        if (cd "$package_dir" && patch --dry-run --batch --fuzz=0 -p1 --reverse <"$patch_file" >/dev/null 2>&1); then
            echo "Passwall patch 已生效，跳过：$patch_file"
            skipped_count=$((skipped_count + 1))
            continue
        fi
        if ! (cd "$package_dir" && patch --dry-run --batch --fuzz=0 -p1 <"$patch_file" >/dev/null); then
            echo "警告：Passwall patch 无法应用（上游源码已变化），已跳过：$patch_file" >&2
            skipped_count=$((skipped_count + 1))
            continue
        fi
        if ! (cd "$package_dir" && patch --batch --fuzz=0 -p1 <"$patch_file" >/dev/null); then
            echo "警告：应用 Passwall patch 失败，已跳过：$patch_file" >&2
            skipped_count=$((skipped_count + 1))
            continue
        fi
        applied_count=$((applied_count + 1))
    done
    echo "PassWall SmartDNS 补丁处理完成：应用 ${applied_count} 个，跳过 ${skipped_count} 个。"
    if [ "$skipped_count" -gt 0 ]; then
        echo "警告：有补丁未生效，PassWall 将使用上游默认 SmartDNS 行为。" >&2
    fi
}


apply_passwall_rules_tweaks() {
    local chnlist_path="$(get_custom_feed_worktree_dir)/luci-app-passwall/root/usr/share/passwall/rules/chnlist"
    if [ -f "$chnlist_path" ]; then
        >"$chnlist_path"
    fi
}


apply_passwall_xray_tweaks() {
    local xray_util_path="$(get_custom_feed_worktree_dir)/luci-app-passwall/luasrc/passwall/util_xray.lua"
    if [ -f "$xray_util_path" ]; then
        sed -i 's/maxRTT = "1s"/maxRTT = "2s"/g' "$xray_util_path"
        sed -i 's/sampling = 3/sampling = 5/g' "$xray_util_path"
    fi
}


apply_passwall_fixes() {
    apply_passwall_smartdns_patches || return 1
    apply_passwall_rules_tweaks || return 1
    apply_passwall_xray_tweaks || return 1
}
