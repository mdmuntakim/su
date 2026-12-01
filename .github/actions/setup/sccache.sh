#!/usr/bin/env bash
set -euo pipefail

# Get latest sccache release tag (strip leading 'v' if needed for asset name)
get_sccache_ver() {
  local tag
  tag=$(curl -fsSL \
    -H "Accept: application/vnd.github+json" \
    ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \
    'https://api.github.com/repos/mozilla/sccache/releases/latest' | jq -r '.tag_name // .name // empty')

  if [ -z "$tag" ] || [ "$tag" = "null" ]; then
    echo "Failed to resolve latest sccache release version" >&2
    return 1
  fi
  printf '%s\n' "$tag"
}

# $1=variant (e.g. x86_64-unknown-linux-musl)
# $2=install_dir
# $3=exe
install_from_gh() {
  local variant="$1"
  local install_dir="$2"
  local exe="$3"

  local tag ver_num url tmp_dir tmp_archive extracted dest
  tag=$(get_sccache_ver)
  ver_num="${tag#v}"

  mkdir -p "$install_dir"
  tmp_dir=$(mktemp -d)
  trap 'rm -rf "$tmp_dir"' RETURN
  tmp_archive="$tmp_dir/sccache.tar.gz"

  # Try release asset with tag first, then without leading 'v'
  for candidate_ver in "$tag" "$ver_num"; do
    url="https://github.com/mozilla/sccache/releases/download/${tag}/sccache-${candidate_ver}-${variant}.tar.gz"
    if curl -fsSL \
      ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \
      -o "$tmp_archive" "$url"; then
      break
    fi
    rm -f "$tmp_archive"
  done

  if [ ! -s "$tmp_archive" ]; then
    echo "Failed to download sccache archive for $variant (tag: $tag)" >&2
    return 1
  fi

  # Verify gzip/tar integrity before installing
  tar -tzf "$tmp_archive" >/dev/null
  tar -xzf "$tmp_archive" -C "$tmp_dir" --wildcards "*/$exe"

  extracted=$(find "$tmp_dir" -maxdepth 2 -type f -name "$exe" | head -n 1)
  if [ -z "$extracted" ] || [ ! -s "$extracted" ]; then
    echo "Binary '$exe' not found inside archive" >&2
    return 1
  fi

  dest="$install_dir/$exe"
  chmod +x "$extracted"
  mv -f "$extracted" "$dest"
}

case "${RUNNER_OS:-}" in
  macOS)
    if ! command -v sccache >/dev/null 2>&1; then
      brew install sccache
    fi
    ;;
  Linux)
    install_from_gh "x86_64-unknown-linux-musl" "/usr/local/bin" "sccache"
    ;;
  Windows)
    install_from_gh "x86_64-pc-windows-msvc" "${USERPROFILE:-$HOME}/.cargo/bin" "sccache.exe"
    ;;
  *)
    echo "Unsupported RUNNER_OS: ${RUNNER_OS:-<unset>}" >&2
    exit 1
    ;;
esac
