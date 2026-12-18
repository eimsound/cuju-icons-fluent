#!/usr/bin/env bash
# Fetch the pinned CleverLang registry dependencies required by tools/icon_gen/clever.toml
# (and their transitive registry dependencies) into the Clever package store
# (${CLEVER_CACHE:-$HOME/.clever}/store, or an explicit STORE_DIR argument).
#
# Adapted from Cuju (Copyright (c) 2026 Cuju contributors, MIT License; see
# LICENSES/cuju.MIT.txt and THIRD-PARTY-NOTICES.md).
#
#   scripts/fetch-icon-gen-deps.sh [STORE_DIR]
#
# Every archive is verified against its pinned byte size and SHA-256 checksum (with
# `sha256sum --check --strict --status`), checked for safe tar members, and unpacked atomically
# into `<store>/sha256-<content_hash>/`. Clever itself also verifies each package's content hash
# on load.
set -euo pipefail

REGISTRY_URL=https://pkg.cleverlang.org/tarballs

# name  version  content_hash  tarball_sha256  tarball_size_in_bytes
PACKAGES=(
  "web 0.2.0 adea95b2c3de6f9c01c66d74f5210407e8c5881b856d9e5fbf10e73172d0e584 3843b655dbc41de21ee47bf71bb8ea5b08c58c337ce86b22251990dfea746aed 18815"
  "https 0.2.0 b76f51c1191a76db47ff219085bb742e5caba295b8d328869ab7c635fb21d3bd cb2de5da4ddc7fbf81a8869829bf64a3d79821a2f9c40e901afa209f61f058a7 13223"
  "tls13 0.2.0 ee5a5c40d8490f556fdaafbbda734addeaf413164f18889ad2cc3ca796e906b9 3e79363cdf084caca202e720ef757792c6e9d859fb6e42141efc84fc15f42533 152216"
  "gzip 0.2.0 5d4e400360857df1d0e41e4d6b98c0dfc7de0e4744b027eb44348c215e3ff375 7ff3a58d85fc02a9468d3853c8b0d7b0b4f51f900b099d27555673bc8f62e2be 40831"
  "tar 0.2.0 a497554fb823c6785a977eeb3bb95c614735329bfbc5e060fb84e443c30d196e 88c2fb5a8ec1fac2a88f0a3928d9e0b14651a47609498a7591dccf9ef3b9953a 28854"
  "crypto 0.2.0 638a3a063fdc7f58702f1d75dfefb0c91a29ed7957553558733f9e8418c22b18 900521f3768537ab3a9ec52c111cd6879dbe918c6573a6ffffb15001ad65f369 193488"
)

die() { echo "fetch-icon-gen-deps: $*" >&2; exit 1; }
say() { echo "fetch-icon-gen-deps: $*" >&2; }

[ "$#" -le 1 ] || die "usage: scripts/fetch-icon-gen-deps.sh [STORE_DIR]"
if [ "$#" -eq 1 ]; then
  store_dir=$1
elif [ -n "${CLEVER_CACHE:-}" ]; then
  store_dir=$CLEVER_CACHE/store
else
  store_dir=$HOME/.clever/store
fi
[ -n "$store_dir" ] || die "STORE_DIR is empty"
if [[ $store_dir != /* ]]; then store_dir=$PWD/$store_dir; fi

missing=0
for entry in "${PACKAGES[@]}"; do
  read -r _ _ content_hash _ _ <<<"$entry"
  if [ ! -f "$store_dir/sha256-$content_hash/clever.toml" ]; then
    missing=1
    break
  fi
done
if [ "$missing" -eq 0 ]; then
  say "all ${#PACKAGES[@]} pinned registry packages already present in $store_dir"
  exit 0
fi

for tool in curl tar sha256sum mktemp stat awk; do
  command -v "$tool" >/dev/null || die "missing $tool"
done

mkdir -p -- "$store_dir"
staging=$(mktemp -d "$store_dir/.staging.XXXXXX")
trap 'rm -rf -- "$staging"' EXIT
unset TAR_OPTIONS

for entry in "${PACKAGES[@]}"; do
  read -r name version content_hash expected_sha256 expected_size <<<"$entry"
  target_dir="$store_dir/sha256-$content_hash"
  if [ -f "$target_dir/clever.toml" ]; then
    continue
  fi
  archive="$staging/$name-$version.tar.gz"
  url="$REGISTRY_URL/$name/$name-$version.tar.gz"
  say "downloading $name@$version ($url)"
  curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
    --connect-timeout 15 --max-time 180 --retry 3 --output "$archive" "$url"

  actual_size=$(stat -c %s "$archive")
  [ "$actual_size" = "$expected_size" ] \
    || die "$name@$version size mismatch: got $actual_size, expected $expected_size"
  echo "$expected_sha256  $archive" | sha256sum --check --strict --status - \
    || die "$name@$version SHA-256 mismatch"

  types=$(tar -tvzf "$archive" | cut -c1 | LC_ALL=C sort -u | tr -d '\n')
  case "$types" in - | d | -d | d-) ;; *)
    die "$name@$version archive has members that are not plain files or directories ($types)"
    ;;
  esac
  tar -tzf "$archive" | LC_ALL=C awk '
    $0 ~ /^\// || $0 ~ /(^|\/)\.\.(\/|$)/ { bad = 1 }
    END { exit bad }' || die "$name@$version archive contains an unsafe path"

  unpacked="$staging/unpacked-$name"
  mkdir -p -- "$unpacked"
  tar -xzf "$archive" -C "$unpacked" --no-same-owner
  [ -f "$unpacked/clever.toml" ] || die "$name@$version archive is missing clever.toml"

  if [ -f "$target_dir/clever.toml" ]; then
    say "$name@$version already present in $target_dir"
    continue
  fi
  if mv -T -- "$unpacked" "$target_dir" 2>/dev/null; then
    say "installed $name@$version -> $target_dir"
  elif [ -f "$target_dir/clever.toml" ]; then
    say "$name@$version already populated in $target_dir"
  else
    die "cannot install $name@$version into existing incomplete path $target_dir (missing clever.toml)"
  fi
done
