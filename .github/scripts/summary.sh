#!/usr/bin/env bash
# Write the build summary, also for failed builds
set -uo pipefail
cd "$GITHUB_WORKSPACE/work" || exit 0

included=() disabled=()

check() {
  local icon=➖
  [ "$2" = success ] && icon=✅
  [ "$2" = failure ] && icon=❌
  echo "| $icon | $1 | ${3:--} |"
}

# feature <name> <enabled> [component or note]
feature() {
  local version
  [ "$2" = true ] || { disabled+=("$1"); return; }
  [ -n "${3:-}" ] || { included+=("$1"); return; }
  version=$(awk -F '\t' -v name="${3:-}" '$1 == name { print $2 }' components.tsv 2>/dev/null)
  echo "| $1 | ${version:-$3} |"
}

list() {
  [ "$#" -gt 1 ] || return 0
  local title=$1 items
  shift
  items=$(printf ' · %s' "$@")
  printf '\n**%s:** %s\n' "$title" "${items# · }"
}

details() {
  [ -s "$2" ] || return 0
  printf '\n<details>\n<summary>%s</summary>\n\n```\n%s\n```\n\n</details>\n' "$1" "$(head -c 20000 "$2")"
}

ksu=false hook=
[ "$VARIANT" = None ] || ksu=true
[ "$VARIANT" = MidoriSU-XX ] && hook=$XX_HOOK_MODE
[ "$VARIANT" = MidoriSU-BK ] && hook=$BK_HOOK_MODE
[ "$ksu" = true ] || USE_SUSFS=false USE_EXTRA_FEATURES=false

cached=$(sed -nE 's/^ *Hits:.*\( *([0-9.]+%)\).*/\1/p' ccache.log 2>/dev/null | head -1)
interface=$(sed -nE 's/^modules: ([0-9]+), kernel symbols used: ([0-9]+),.*/\1 modules · \2 symbols/p' modules.log 2>/dev/null)
layouts=$(sed -nE 's/^structures: .* ([0-9]+) in both.*/\1 structures/p' layouts.log 2>/dev/null)

{
  echo "# Kernel $CFG_KERNEL_VERSION · $CFG_DEVICE"
  echo
  if [ "$JOB_STATUS" = success ]; then
    echo "> [!TIP]"
    echo "> Built and matched to the GrapheneOS \`$CFG_RELEASE\` drivers."
  else
    echo "> [!CAUTION]"
    echo "> This build failed and was not packaged."
  fi

  if [ -n "${PACKAGE_URL:-}" ]; then
    echo
    echo "### Package"
    echo
    echo "**[$ZIP_NAME]($PACKAGE_URL)** · $(($(stat -c %s "$ZIP_NAME") / 1048576)) MB"
    echo
    echo "SHA-256 \`$(sha256sum "$ZIP_NAME" | cut -d' ' -f1)\`"
  fi

  echo
  echo "### Checks"
  echo
  echo "| | Check | Details |"
  echo "| :---: | --- | --- |"
  check "Compilation" "$COMPILE_RESULT" "${COMPILE_TIME:-}${cached:+ · $cached cached}"
  check "Driver interface" "$MODULES_RESULT" "$interface"
  check "Structure layouts" "$LAYOUTS_RESULT" "$layouts"

  echo
  echo "### Features"
  echo
  echo "| Feature | Version |"
  echo "| --- | --- |"
  feature "KernelSU" "$ksu" "$VARIANT"
  [ -z "$hook" ] || echo "| ↳ Hook mode | $hook |"
  feature "SUSFS" "$USE_SUSFS" "SUSFS"
  feature "Re:Kernel" "$USE_REKERNEL" "Re:Kernel"
  feature "Re:Kernel-X" "$USE_REKERNEL" "Re:Kernel-X"
  feature "VPNHide Next" "$USE_VPNHIDE" "VPNHide Next"
  feature "NoMount" "$USE_NOMOUNT" "NoMount"
  feature "fgetpriority" "$USE_FGETPRIORITY" "fgetpriority"
  feature "Driver Partitions" "$PACKAGE_PARTITIONS" "GrapheneOS $CFG_RELEASE"
  feature "Extra Features & Fixes" "$USE_EXTRA_FEATURES"
  feature "RKP vb_state Green" "$USE_RKPVB"
  feature "Droidspaces & NTSync" "$USE_DROIDSPACES"
  feature "ADIOS I/O Scheduler" "$USE_ADIOS"
  feature "TCP BBRv1 / BBRv3" true
  feature "IPSET & Enhanced NAT" true
  feature "CVE-2024-43093 Fix" true
  feature "FUSE-BPF Leak Fix" true
  feature "KernelSU Debug" "$USE_KSU_DEBUG"
  list "Also included" "${included[@]}"
  list "Disabled" "${disabled[@]}"

  echo
  echo "### Build"
  echo
  echo "| | |"
  echo "| --- | --- |"
  echo "| Name | \`$CFG_KERNEL_VERSION${KERNEL_NAME:-}\` |"
  echo "| Source | [\`${CFG_KERNEL_COMMIT:0:12}\`](https://github.com/$CFG_KERNEL_REPO/commit/$CFG_KERNEL_COMMIT) |"
  echo "| Time | ${KBUILD_BUILD_TIMESTAMP:--} |"
  echo "| Builder | ${KBUILD_BUILD_USER:-}@${KBUILD_BUILD_HOST:-} |"
  echo "| Compiler | Clang $CFG_CLANG_VERSION · Rust $CFG_RUST_VERSION |"

  if [ "$JOB_STATUS" != success ]; then
    grep -hE 'error:|undefined symbol|\*\*\* \[' build.log > errors.log 2>/dev/null
    details "Compiler errors" errors.log
    [ "$MODULES_RESULT" = failure ] && details "Driver interface report" modules.log
    [ "$LAYOUTS_RESULT" = failure ] && details "Structure layout report" layouts.log
  fi
  details "Config changes against the prebuilt kernel" config.diff
} >> "$GITHUB_STEP_SUMMARY"
