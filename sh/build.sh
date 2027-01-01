#!/usr/bin/env bash

set -e

# 所有构建路径以脚本所在仓库为锚，不依赖调用目录。
# 约定：脚本在 sh/，设备资源在 res/<机型>/，配置在 config/，不再引用外部同步目录。
REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
ORCH_ROOT="$REPO_ROOT"
LIB_DIR="$ORCH_ROOT/sh"
ASSET_DIR="$ORCH_ROOT/res/ax6"
CONFIG_DIR="$ORCH_ROOT/config"

# 上游源码树的固定约定与构建期常量（原先定义在外部 update.sh 中）
FEEDS_CONF="feeds.conf.default"
GOLANG_REPO="https://github.com/sbwml/packages_lang_golang"
GOLANG_BRANCH="27.x"
THEME_SET="vantage"
LAN_ADDR="192.168.123.1"

Dev=$1
Build_Mod=$2

SUPPORTED_DEVS=()

# 只有 compilecfg 与 deconfig 同名成对存在的设备才可构建。
collect_supported_devs() {
    local ini_file
    local dev_key
    local IFS

    SUPPORTED_DEVS=()

    for ini_file in "$CONFIG_DIR"/compilecfg/*.ini; do
        [[ -f "$ini_file" ]] || continue

        dev_key=$(basename "$ini_file" .ini)
        if [[ -f "$CONFIG_DIR/$dev_key.config" ]]; then
            SUPPORTED_DEVS+=("$dev_key")
        fi
    done

    if [[ ${#SUPPORTED_DEVS[@]} -eq 0 ]]; then
        return
    fi

    IFS=$'\n' SUPPORTED_DEVS=($(printf '%s\n' "${SUPPORTED_DEVS[@]}" | LC_ALL=C sort))
}

print_usage() {
    echo "Usage: $0 <device> [debug|container|container_debug|config_preview]"
    echo "       $0"
}

print_supported_devs() {
    local index

    echo "Supported devices:"
    for ((index = 0; index < ${#SUPPORTED_DEVS[@]}; index++)); do
        printf "  %d) %s\n" "$((index + 1))" "${SUPPORTED_DEVS[index]}"
    done
}

prompt_select_dev() {
    local input
    local selected_index

    while true; do
        print_supported_devs
        printf "Select device by number (q to quit): "

        if ! read -r input; then
            echo
            echo "Cancelled."
            exit 1
        fi

        if [[ "$input" =~ ^[[:space:]]*[qQ][[:space:]]*$ ]]; then
            echo "Cancelled."
            exit 1
        fi

        if [[ "$input" =~ ^[[:space:]]*([0-9]+)[[:space:]]*$ ]]; then
            selected_index=${BASH_REMATCH[1]}
            if ((selected_index >= 1 && selected_index <= ${#SUPPORTED_DEVS[@]})); then
                Dev=${SUPPORTED_DEVS[selected_index - 1]}
                return
            fi
        fi

        echo "Invalid selection. Please enter a number between 1 and ${#SUPPORTED_DEVS[@]}."
    done
}

prompt_select_build_mode() {
    local input

    while true; do
        echo "Build mode:"
        echo "  1) normal"
        echo "  2) debug"
        echo "  3) container"
        echo "  4) container_debug"
        echo "  5) config_preview"
        printf "Select build mode (1-5, q to quit): "

        if ! read -r input; then
            echo
            echo "Cancelled."
            exit 1
        fi

        if [[ "$input" =~ ^[[:space:]]*[qQ][[:space:]]*$ ]]; then
            echo "Cancelled."
            exit 1
        fi

        if [[ "$input" =~ ^[[:space:]]*1[[:space:]]*$ ]]; then
            Build_Mod=""
            return
        fi

        if [[ "$input" =~ ^[[:space:]]*2[[:space:]]*$ ]]; then
            Build_Mod="debug"
            return
        fi

        if [[ "$input" =~ ^[[:space:]]*3[[:space:]]*$ ]]; then
            Build_Mod="container"
            return
        fi

        if [[ "$input" =~ ^[[:space:]]*4[[:space:]]*$ ]]; then
            Build_Mod="container_debug"
            return
        fi

        if [[ "$input" =~ ^[[:space:]]*5[[:space:]]*$ ]]; then
            Build_Mod="config_preview"
            return
        fi

        echo "Invalid selection. Please enter 1, 2, 3, 4, or 5."
    done
}

is_interactive_terminal() {
    [[ -t 0 && -t 1 ]]
}

validate_build_mode() {
    case "$Build_Mod" in
        ""|debug|container|container_debug|config_preview)
            return 0
            ;;
        *)
            echo "Error: unsupported build mode: $Build_Mod" >&2
            print_usage >&2
            exit 1
            ;;
    esac
}

if [[ $# -eq 0 ]]; then
    collect_supported_devs

    if [[ ${#SUPPORTED_DEVS[@]} -eq 0 ]]; then
        echo "Error: no supported devices found."
        exit 1
    fi

    if ! is_interactive_terminal; then
        print_usage
        print_supported_devs
        exit 1
    fi

    prompt_select_dev

    if [[ -z $Build_Mod ]]; then
        prompt_select_build_mode
    fi
fi

CONFIG_FILE="$CONFIG_DIR/$Dev.config"
INI_FILE="$CONFIG_DIR/compilecfg/$Dev.ini"

if [[ ! -f $CONFIG_FILE ]]; then
    echo "Config not found: $CONFIG_FILE"
    exit 1
fi

if [[ ! -f $INI_FILE ]]; then
    echo "INI file not found: $INI_FILE"
    exit 1
fi

validate_build_mode

BASE_CONFIG_FILE="$CONFIG_DIR/ax6/common/compile_base.config"
CONFIG_FRAGMENT_DIR="$CONFIG_DIR/ax6/common"
DEFAULT_CONFIG_FRAGMENTS=()
ADD_CONFIG_FRAGMENT_LIST=()
REMOVE_CONFIG_FRAGMENT_LIST=()
EFFECTIVE_CONFIG_FRAGMENTS=()

# 通用骨架函数库（原外部 modules/，现位于 sh/lib/）
source "$LIB_DIR/lib/common.sh"
source "$LIB_DIR/lib/network.sh"
source "$LIB_DIR/lib/feed_sync.sh"
source "$LIB_DIR/lib/config.sh"
source "$LIB_DIR/lib/feeds.sh"
source "$LIB_DIR/lib/repo.sh"
source "$LIB_DIR/lib/custom_feed.sh"
source "$LIB_DIR/lib/verify.sh"
source "$LIB_DIR/lib/docker.sh"
source "$LIB_DIR/lib/source_sync.sh"
source "$LIB_DIR/lib/feed_fixes.sh"
source "$LIB_DIR/lib/target_fixes.sh"
source "$LIB_DIR/lib/netfilter_fixes.sh"
source "$LIB_DIR/lib/default_settings.sh"
source "$LIB_DIR/lib/luci_fixes.sh"
source "$LIB_DIR/lib/service_fixes.sh"
source "$LIB_DIR/lib/passwall_fixes.sh"
source "$LIB_DIR/lib/container_build.sh"
source "$LIB_DIR/lib/post_config_fixes.sh"

# 设备入口：feeds 更新前 / feeds 安装前 / feeds 安装后
source "$LIB_DIR/ax6_imm_diy-part1.sh"
source "$LIB_DIR/ax6_imm_diy-part2.sh"

if [[ ! -f "$BASE_CONFIG_FILE" ]]; then
    echo "Base config not found: $BASE_CONFIG_FILE" >&2
    exit 1
fi

if [[ $Build_Mod == "container" ]]; then
    run_container_build ""
    exit 0
fi

if [[ $Build_Mod == "container_debug" ]]; then
    run_container_build "debug"
    exit 0
fi

# 读取设备元信息，确定上游源码和构建目录。
REPO_URL=$(read_ini_by_key "REPO_URL")
REPO_BRANCH=$(read_ini_by_key "REPO_BRANCH")
REPO_BRANCH=${REPO_BRANCH:-main}
BUILD_DIR=$(read_ini_by_key "BUILD_DIR")
COMMIT_HASH=$(read_ini_by_key "COMMIT_HASH")
COMMIT_HASH=${COMMIT_HASH:-none}

resolve_config_fragments

if [[ $Build_Mod == "config_preview" ]]; then
    print_config_preview
    exit 0
fi

if [[ -d "$REPO_ROOT/action_build" ]]; then
    # GitHub Actions 使用 action_build 作为固定构建目录。
    BUILD_DIR="action_build"
fi
if [[ -z "$BUILD_DIR" ]]; then
    echo "BUILD_DIR is not configured in $INI_FILE" >&2
    exit 1
fi
BUILD_ROOT="$BUILD_DIR"
[[ "$BUILD_ROOT" == /* ]] || BUILD_ROOT="$REPO_ROOT/$BUILD_ROOT"
# 与原 update.sh 一致：后续模块统一使用绝对路径
BUILD_DIR="$BUILD_ROOT"

# 构建阶段顺序与原 update.sh 完全一致，设备自定义只在两个 diy 入口里挂载。
clone_repo
validate_build_repo
cd "$BUILD_ROOT"
clean_up
reset_feeds_conf

# 阶段 1：feeds 更新之前的设备准备
ax6_diy_part1

# 阶段 2：拉取上游 feeds 工作树
update_feeds

# 阶段 3：feeds 安装之前的设备修正（包清理、源码替换、补丁）
ax6_diy_part2_pre_install

# 阶段 4：安装 feeds
install_feeds

# 阶段 5：安装之后的收尾修正
ax6_diy_part2_post_install

apply_config
print_config_fragment_summary
remove_uhttpd_dependency

cd "$BUILD_ROOT"
make defconfig

sync_x86_64_distfeeds

if [[ $Build_Mod == "debug" ]]; then
    exit 0
fi

if [[ "${GITHUB_ACTIONS:-false}" == "true" ]]; then
    bash "$LIB_DIR/ci/prepare_rust_host.sh" prepare "$BUILD_ROOT"
    if [[ -f "$BUILD_ROOT/.wrt-rust-prebuilt-state" ]]; then
        cleanup_rust_host_prebuilt() {
            local exit_status=$?
            trap - EXIT
            if ! bash "$LIB_DIR/ci/prepare_rust_host.sh" cleanup "$BUILD_ROOT"; then
                echo "Failed to restore cached Rust host files." >&2
                exit_status=1
            fi
            exit "$exit_status"
        }
        trap cleanup_rust_host_prebuilt EXIT
    fi
fi

TARGET_DIR="$BUILD_ROOT/bin/targets"
if [[ -d $TARGET_DIR ]]; then
    find "$TARGET_DIR" -type f \( -name "*.bin" -o -name "*.manifest" -o -name "*efi.img.gz" -o -name "*.itb" -o -name "*.fip" -o -name "*.ubi" -o -name "*.tar.gz" \) -exec rm -f {} +
fi

make download -j$(($(nproc) * 2))
make -j$(($(nproc) + 1)) || make -j1 V=s

cd "$BUILD_ROOT/bin/packages"
tar -zcvf Packages.tar.gz ./*
cp Packages.tar.gz "$BUILD_ROOT/bin/targets/"
cd "$BUILD_ROOT"

FIRMWARE_DIR="$ORCH_ROOT/firmware"
\rm -rf "$FIRMWARE_DIR"
mkdir -p "$FIRMWARE_DIR"
find "$TARGET_DIR" -type f \( -name "*.bin" -o -name "*.manifest" -o -name "*efi.img.gz" -o -name "*.itb" -o -name "*.fip" -o -name "*.ubi" -o -name "*.tar.gz" \) -exec cp -f {} "$FIRMWARE_DIR/" \;
\rm -f "$ORCH_ROOT/firmware/Packages.manifest" 2>/dev/null

if [[ -d action_build ]]; then
    make clean
fi
