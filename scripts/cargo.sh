#!/usr/bin/env bash
# Cargo wrapper installed by the cargo_toolchain ROS 2 package.
#
# Selects a cargo binary according to the CARGO_SELECTION_STRATEGY environment variable.
#
# Strategies:
#   GREATEST_VERSION          Pick the cargo binary reporting the highest version (default).
#   FIRST_IN_PATH             Pick the first cargo binary found in PATH.
#   FIXED_PATH:<path>         Use the binary at <path>.
#   FIXED_VERSION:<version>   Use the binary whose `cargo --version` matches <version>;
#                             exits with an error if not found.
#   RUSTUP                    Use the cargo managed by rustup; exits with an error if
#                             rustup is not installed.

set -uo pipefail

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

# Resolve own real path so we can exclude this wrapper from the candidate list.
_self=$(realpath "$0" 2>/dev/null || echo "$0")

# Print the version string (e.g. "1.91.0") for a given cargo binary, or empty on failure.
_cargo_version() {
    "$1" --version 2>/dev/null | sed -n 's/^cargo \([0-9][0-9.]*\).*/\1/p'
}

# Enumerate all cargo / cargo-X.Y executables visible in PATH.
# - Excludes this wrapper script.
# - Deduplicates by resolved real path.
# - Preserves PATH order.
_cargo_find_all() {
    declare -A _seen=()
    local IFS=':'
    for _dir in $PATH; do
        [[ -d "$_dir" ]] || continue
        for _bin in "$_dir/cargo" "$_dir"/cargo-[0-9]*; do
            [[ -x "$_bin" ]] || continue
            local _real
            _real=$(realpath "$_bin" 2>/dev/null || echo "$_bin")
            [[ "$_real" == "$_self" ]] && continue
            [[ -v _seen["$_real"] ]] && continue
            _seen["$_real"]=1
            printf '%s\n' "$_bin"
        done
    done
}

# Log the selected binary before exec-ing it.
_cargo_log_selection() {
    local _strat="$1" _bin="$2"
    local _ver
    _ver=$(_cargo_version "$_bin")
    echo "cargo_toolchain: strategy=${_strat} path=${_bin} version=${_ver}" >&2
}

# ---------------------------------------------------------------------------
# Strategy dispatch
# ---------------------------------------------------------------------------

_strategy="${CARGO_SELECTION_STRATEGY:-GREATEST_VERSION}"

case "$_strategy" in

  GREATEST_VERSION)
    _best_bin="" _best_ver=""
    while IFS= read -r _bin; do
        _ver=$(_cargo_version "$_bin")
        [[ -z "$_ver" ]] && continue
        if [[ -z "$_best_ver" ]]; then
            _best_bin="$_bin" _best_ver="$_ver"
        else
            _newest=$(printf '%s\n%s\n' "$_best_ver" "$_ver" | sort -V | tail -1)
            if [[ "$_newest" == "$_ver" && "$_ver" != "$_best_ver" ]]; then
                _best_bin="$_bin" _best_ver="$_ver"
            fi
        fi
    done < <(_cargo_find_all)
    if [[ -z "$_best_bin" ]]; then
        echo "cargo_toolchain: no cargo executable found in PATH" >&2
        exit 1
    fi
    _cargo_log_selection "GREATEST_VERSION" "$_best_bin"
    exec "$_best_bin" "$@"
    ;;

  FIRST_IN_PATH)
    _bin=$(_cargo_find_all | head -1)
    if [[ -z "$_bin" ]]; then
        echo "cargo_toolchain: no cargo executable found in PATH" >&2
        exit 1
    fi
    _cargo_log_selection "FIRST_IN_PATH" "$_bin"
    exec "$_bin" "$@"
    ;;

  FIXED_PATH:*)
    _bin="${_strategy#FIXED_PATH:}"
    if [[ ! -x "$_bin" ]]; then
        echo "cargo_toolchain: FIXED_PATH '$_bin' is not executable" >&2
        exit 1
    fi
    _cargo_log_selection "FIXED_PATH" "$_bin"
    exec "$_bin" "$@"
    ;;

  FIXED_VERSION:*)
    _want="${_strategy#FIXED_VERSION:}"
    while IFS= read -r _bin; do
        _ver=$(_cargo_version "$_bin")
        if [[ "$_ver" == "$_want" ]]; then
            _cargo_log_selection "FIXED_VERSION" "$_bin"
            exec "$_bin" "$@"
        fi
    done < <(_cargo_find_all)
    echo "cargo_toolchain: no cargo with version '$_want' found in PATH" >&2
    exit 1
    ;;

  RUSTUP)
    if ! command -v rustup &>/dev/null; then
        echo "cargo_toolchain: rustup is not installed" >&2
        exit 1
    fi
    _bin=$(rustup which cargo 2>/dev/null)
    if [[ -z "$_bin" || ! -x "$_bin" ]]; then
        echo "cargo_toolchain: rustup could not locate cargo" >&2
        exit 1
    fi
    _cargo_log_selection "RUSTUP" "$_bin"
    exec "$_bin" "$@"
    ;;

  *)
    echo "cargo_toolchain: unknown CARGO_SELECTION_STRATEGY '$_strategy'" >&2
    printf '  Valid values: GREATEST_VERSION, FIRST_IN_PATH, FIXED_PATH:<path>, FIXED_VERSION:<version>, RUSTUP\n' >&2
    exit 1
    ;;

esac
