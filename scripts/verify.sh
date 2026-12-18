#!/usr/bin/env bash
# Reproducible local and CI verification for cuju-icons-fluent.
#
# Adapted from Cuju (Copyright (c) 2026 Cuju contributors, MIT License; see
# LICENSES/cuju.MIT.txt and THIRD-PARTY-NOTICES.md).
#
#   scripts/verify.sh               # every core step, in order, stopping at the first failure
#   scripts/verify.sh STEP...       # only these steps, in the order given
#   scripts/verify.sh --list        # print the steps
#
# Core steps (the default, in this order):
#   prereqs  pinned clever toolchain, sibling ../cuju checkout, tools/icon_gen store deps, CLI tools
#   fmt      clever fmt --check on every tracked .clvr file
#   check    clever check, one file per process, across codec/, src/, tests/, and tools/icon_gen/
#   codec    codec check, unit test, property-tested laws (JSON verified), and zero-trap check
#   tests    decoder/svg_emit zero-trap checks + offline library & generator smoke suites
#
# Environment:
#   CUJU_ICONS_VERIFY_JOBS      parallelism ceiling in 1..64 (default: min(nproc, 4))
#   CUJU_ICONS_CHECK_JOBS       parallel clever check / smoke processes in 1..64
#                               (default: min(CUJU_ICONS_VERIFY_JOBS, 2) for memory safety)
#   CUJU_ICONS_VERIFY_LOG_DIR   parent directory under which a unique verify-run.XXXXXX directory
#                               is created to hold logs and the temporary bin/clever symlink
#                               (never deletes or overwrites pre-existing files in that directory;
#                               relative paths are resolved from the calling directory)
#   CUJU_ICONS_TIMEOUT_<STEP>   per-command timeout in seconds (1..86400), e.g.
#                               CUJU_ICONS_TIMEOUT_CHECK=300
#   CLEVER, CUJU_CLEVER_BIN     which clever binary to run (defaults to `clever` on PATH; shim
#                               is unwrapped to the pinned toolchain binary selected for this repo)
#   CLEVER_CACHE                Clever package cache directory (default: $HOME/.clever; relative
#                               paths are resolved from the calling directory)
set -euo pipefail

caller_dir=$PWD
repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
cd -- "$repo_root"

CORE_STEPS=(prereqs fmt check codec tests)
CHECK_ROOTS=(codec src tests tools/icon_gen)

# Pinned registry dependencies required by tools/icon_gen/clever.toml (direct + transitive).
ICON_GEN_STORE_DEPS=(
  "web adea95b2c3de6f9c01c66d74f5210407e8c5881b856d9e5fbf10e73172d0e584"
  "https b76f51c1191a76db47ff219085bb742e5caba295b8d328869ab7c635fb21d3bd"
  "tls13 ee5a5c40d8490f556fdaafbbda734addeaf413164f18889ad2cc3ca796e906b9"
  "gzip 5d4e400360857df1d0e41e4d6b98c0dfc7de0e4744b027eb44348c215e3ff375"
  "tar a497554fb823c6785a977eeb3bb95c614735329bfbc5e060fb84e443c30d196e"
  "crypto 638a3a063fdc7f58702f1d75dfefb0c91a29ed7957553558733f9e8418c22b18"
)

# Offline smoke entry points: "<working_subdir> <file_relative_to_subdir> <function_name> <repo_rel_file>"
SMOKE_ENTRIES=(
  ". tests/icons_smoke.clvr iconsSmoke tests/icons_smoke.clvr"
  "tools/icon_gen tests/core_tests.clvr coreSmoke tools/icon_gen/tests/core_tests.clvr"
  "tools/icon_gen tests/fetcher_tests.clvr fetcherSmoke tools/icon_gen/tests/fetcher_tests.clvr"
)

die() { echo "verify: $*" >&2; exit 1; }
note() { echo "verify: $*"; }

# Positive integer without a leading zero within [min, max].
bounded_int() {
  local value=$1 minimum=$2 maximum=$3
  case "$value" in '' | *[!0-9]* | 0*) return 1 ;; esac
  [ "$value" -ge "$minimum" ] && [ "$value" -le "$maximum" ]
}

default_jobs=$(nproc 2>/dev/null || echo 1)
if ! bounded_int "$default_jobs" 1 64; then default_jobs=4; fi
if [ "$default_jobs" -gt 4 ]; then default_jobs=4; fi
jobs=${CUJU_ICONS_VERIFY_JOBS:-$default_jobs}
bounded_int "$jobs" 1 64 || die "CUJU_ICONS_VERIFY_JOBS must be an integer in 1..64 (got '$jobs')"

default_check_jobs=$jobs
if [ "$default_check_jobs" -gt 2 ]; then default_check_jobs=2; fi
check_jobs=${CUJU_ICONS_CHECK_JOBS:-$default_check_jobs}
bounded_int "$check_jobs" 1 64 || die "CUJU_ICONS_CHECK_JOBS must be an integer in 1..64 (got '$check_jobs')"

step_timeout() {
  local name="CUJU_ICONS_TIMEOUT_${1^^}"
  local value=${!name:-$2}
  bounded_int "$value" 1 86400 || die "$name must be an integer in 1..86400 (got '$value')"
  echo "$value"
}

read_toolchain_pin() {
  local file=$1 value
  [ -f "$file" ] || die "missing toolchain pin file: $file"
  value=$(sed -e 's/#.*//' -e 's/[[:space:]]//g' "$file" | grep -v '^$' | head -n 1)
  [[ "$value" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "$file holds no valid version: '$value'"
  echo "$value"
}

lookup_clever() {
  local label=$1 found=$2
  if [[ $found != */* ]]; then
    found=$(cd -- "$caller_dir" && type -P -- "$found") \
      || { echo "verify: $label '$2' not found on PATH" >&2; return 1; }
  elif [[ $found != /* ]]; then
    found=$caller_dir/$found
  fi
  if [ ! -f "$found" ] || [ ! -x "$found" ]; then
    echo "verify: $label '$2' is not an executable file" >&2
    return 1
  fi
  realpath -e -- "$found"
}

unwrap_clever() {
  local label=$1 candidate=$2 output lines directory target
  if ! output=$(cd -- "$repo_root" && timeout 60 "$candidate" toolchain show 2>/dev/null </dev/null); then
    if [[ ${output%%$'\n'*} == *"not installed"* ]]; then
      echo "verify: $label is the clever toolchain shim ($candidate); for $repo_root it says: ${output%%$'\n'*}" >&2
      return 1
    fi
    echo "$candidate"
    return 0
  fi
  lines=$(printf '%s\n' "$output" | wc -l)
  directory=${output#*$'\n'}
  if [ "$lines" -ne 2 ] || [[ ${output%%$'\n'*} != [0-9]*" ("*")" ]] || [[ $directory != /* ]]; then
    echo "verify: $label ($candidate): unexpected 'toolchain show' output from $repo_root:" >&2
    printf '%s\n' "$output" | sed 's/^/    /' >&2
    return 1
  fi
  target=$directory/bin/clever
  if [ ! -f "$target" ] || [ ! -x "$target" ]; then
    echo "verify: $label ($candidate) selects $directory, which has no executable bin/clever" >&2
    return 1
  fi
  target=$(realpath -e -- "$target") || return 1
  if (cd -- "$repo_root" && timeout 60 "$target" toolchain show) >/dev/null 2>&1 </dev/null; then
    echo "verify: $label ($candidate) selects $target, which is itself a toolchain shim" >&2
    return 1
  fi
  echo "verify: $label ($candidate) is the clever toolchain shim; using toolchain binary: $target" >&2
  echo "$target"
}

resolve_clever() {
  local from_clever="" from_bin="" chosen wanted_version actual_version directory
  command -v timeout >/dev/null || { echo "verify: GNU timeout not found" >&2; return 1; }
  command -v realpath >/dev/null || { echo "verify: realpath not found" >&2; return 1; }
  if [ -n "${CLEVER:-}" ]; then
    from_clever=$(lookup_clever CLEVER "$CLEVER") || return 1
    from_clever=$(unwrap_clever CLEVER "$from_clever") || return 1
  fi
  if [ -n "${CUJU_CLEVER_BIN:-}" ]; then
    from_bin=$(lookup_clever CUJU_CLEVER_BIN "$CUJU_CLEVER_BIN") || return 1
    from_bin=$(unwrap_clever CUJU_CLEVER_BIN "$from_bin") || return 1
  fi
  if [ -n "$from_clever" ] && [ -n "$from_bin" ] && [ "$from_clever" != "$from_bin" ]; then
    echo "verify: CLEVER ($CLEVER) runs $from_clever but CUJU_CLEVER_BIN ($CUJU_CLEVER_BIN) runs $from_bin; unset one" >&2
    return 1
  fi
  chosen=${from_clever:-$from_bin}
  if [ -z "$chosen" ]; then
    chosen=$(lookup_clever "clever on PATH" clever) \
      || { echo "verify: set CLEVER or CUJU_CLEVER_BIN, or put the pinned clever on PATH" >&2; return 1; }
    chosen=$(unwrap_clever "clever on PATH" "$chosen") || return 1
  fi
  wanted_version=$(read_toolchain_pin "$repo_root/clever-toolchain") || return 1
  for directory in / "$repo_root"; do
    actual_version=$(cd -- "$directory" && timeout 60 "$chosen" --version </dev/null) \
      || { echo "verify: '$chosen --version' failed in $directory" >&2; return 1; }
    case "$actual_version" in
      "clever $wanted_version "* | "clever $wanted_version") ;;
      *)
        echo "verify: clever-toolchain pins $wanted_version but '$chosen --version' in $directory says: $actual_version" >&2
        return 1
        ;;
    esac
  done
  echo "$chosen"
}

# Fail-closed NUL-separated file listing written to $1 for extension $2 under roots $3...
# Avoids process substitution so git/find failures are checked directly.
write_file_list() {
  local destination=$1 extension=$2 root raw_list git_top
  shift 2
  raw_list=$(mktemp "$log_dir/raw-files.XXXXXX")
  local pathspecs=()
  for root in "$@"; do pathspecs+=("$root/*.$extension"); done
  git_top=$(git rev-parse --show-toplevel 2>/dev/null || true)
  if [ "$git_top" = "$repo_root" ]; then
    git ls-files -z --cached --others --exclude-standard -- "${pathspecs[@]}" >"$raw_list" \
      || { rm -f -- "$raw_list"; die "git ls-files failed for ${pathspecs[*]}"; }
  else
    find "$@" \( -name build -o -name artifacts -o -name .clever -o -name target \) -prune \
      -o -type f -name "*.$extension" -print0 >"$raw_list" \
      || { rm -f -- "$raw_list"; die "find failed under $*"; }
  fi
  : >"$destination"
  local file
  while IFS= read -r -d '' file; do
    if [ -f "$file" ]; then
      printf '%s\0' "$file" >>"$destination"
    fi
  done <"$raw_list"
  rm -f -- "$raw_list"
}

count_nul_entries() {
  tr -cd '\0' <"$1" | wc -c
}

check_zero_sites() {
  local label=$1 file=$2 timeout_seconds=$3 output_log=$4
  timeout --kill-after=30 "$timeout_seconds" "$CLEVER" checks "$file" --input >"$output_log" 2>&1 </dev/null \
    || {
      echo "verify: clever checks $file --input failed:" >&2
      sed 's/^/    /' "$output_log" >&2
      return 1
    }
  if ! grep -qF "total: 0 sites" "$output_log"; then
    echo "verify: $label ($file) reported non-zero runtime check sites:" >&2
    sed 's/^/    /' "$output_log" >&2
    return 1
  fi
  note "$label ($file): $(head -n 1 -- "$output_log")"
}

verify_clever_test_json() {
  local mode=$1 expected_name=$2 json_file=$3
  python3 -E - "$mode" "$expected_name" "$json_file" <<'PY'
import json
import sys

mode, expected_name, json_path = sys.argv[1], sys.argv[2], sys.argv[3]

def fail(message: str) -> None:
    print(f"verify: {message}", file=sys.stderr)
    sys.exit(1)

def is_positive_int(value: object) -> bool:
    return type(value) is int and value > 0

try:
    with open(json_path, "r", encoding="utf-8") as handle:
        data = json.load(handle)
except Exception as exc:
    fail(f"invalid JSON in {json_path}: {exc}")

if not isinstance(data, dict):
    fail(f"expected top-level JSON object in {json_path}")

proven = data.get("proven")
if not isinstance(proven, list) or proven != []:
    fail(f"expected proven == [] in {json_path}, got {proven!r}")

tests = data.get("tests")
laws = data.get("laws")
if not isinstance(tests, list) or not isinstance(laws, list):
    fail(f"expected tests and laws lists in {json_path}")

for group_name, entries in (("tests", tests), ("laws", laws)):
    for entry in entries:
        if not isinstance(entry, dict) or entry.get("status") != "ok":
            fail(f"non-ok entry in {group_name} ({json_path}): {entry!r}")

if mode == "test":
    if laws != []:
        fail(f"expected empty laws list for unit test '{expected_name}', got {laws!r}")
    if len(tests) != 1:
        fail(f"expected exactly 1 test entry for '{expected_name}', got {len(tests)}")
    entry = tests[0]
    if entry.get("test") != expected_name:
        fail(f"expected test name {expected_name!r}, got {entry.get('test')!r}")
    if not is_positive_int(entry.get("inputs")):
        fail(f"expected positive integer inputs for test '{expected_name}', got {entry.get('inputs')!r}")
elif mode == "law":
    if tests != []:
        fail(f"expected empty tests list for law '{expected_name}', got {tests!r}")
    if len(laws) != 1:
        fail(f"expected exactly 1 law entry for '{expected_name}', got {len(laws)}")
    entry = laws[0]
    if entry.get("name") != expected_name:
        fail(f"expected law name {expected_name!r}, got {entry.get('name')!r}")
    if entry.get("kind") != "law":
        fail(f"expected kind == 'law' for '{expected_name}', got {entry.get('kind')!r}")
    if not is_positive_int(entry.get("inputs")):
        fail(f"expected positive integer inputs for law '{expected_name}', got {entry.get('inputs')!r}")
    if not is_positive_int(entry.get("accepted")):
        fail(f"expected positive integer accepted for law '{expected_name}', got {entry.get('accepted')!r}")
else:
    fail(f"unknown JSON verification mode: {mode!r}")
PY
}

# ---- steps ---------------------------------------------------------------------------------

step_prereqs() {
  local missing=0
  need() {
    if ! command -v "$1" >/dev/null 2>&1; then
      echo "  missing: $1 ($2)" >&2
      missing=1
    fi
  }
  need timeout "GNU coreutils"
  need xargs "GNU findutils"
  need realpath "GNU coreutils"
  need cmp "GNU diffutils"
  need python3 "Python 3"
  need sed "sed"
  need tr "GNU coreutils"
  need mktemp "GNU coreutils"
  need wc "GNU coreutils"
  [ "$missing" -eq 0 ] || die "missing prerequisites"

  local root_pin codec_pin generator_pin version_output
  root_pin=$(read_toolchain_pin "$repo_root/clever-toolchain")
  codec_pin=$(read_toolchain_pin "$repo_root/codec/clever-toolchain")
  generator_pin=$(read_toolchain_pin "$repo_root/tools/icon_gen/clever-toolchain")
  [ "$codec_pin" = "$root_pin" ] \
    || die "codec/clever-toolchain ($codec_pin) disagrees with ./clever-toolchain ($root_pin)"
  [ "$generator_pin" = "$root_pin" ] \
    || die "tools/icon_gen/clever-toolchain ($generator_pin) disagrees with ./clever-toolchain ($root_pin)"

  version_output=$(timeout 60 "$CLEVER" --version </dev/null) \
    || die "failed to probe '$CLEVER --version'"
  case "$version_output" in
    "clever $root_pin "* | "clever $root_pin") ;;
    *) die "unexpected clever version output: $version_output (expected $root_pin)" ;;
  esac
  note "clever: $CLEVER ($version_output); bare \`clever\` on PATH: $(type -P clever)"
  note "toolchain pins match: $root_pin (root, codec, tools/icon_gen)"

  [ -f "$repo_root/../cuju/clever.toml" ] \
    || die "sibling Cuju checkout missing: expected $repo_root/../cuju/clever.toml"
  note "sibling cuju: $(realpath -e -- "$repo_root/../cuju")"

  local store_dir entry package_name content_hash missing_deps=0
  if [ -n "${CLEVER_CACHE:-}" ]; then
    store_dir=$CLEVER_CACHE/store
  else
    store_dir=$HOME/.clever/store
  fi
  for entry in "${ICON_GEN_STORE_DEPS[@]}"; do
    read -r package_name content_hash <<<"$entry"
    if [ ! -f "$store_dir/sha256-$content_hash/clever.toml" ]; then
      echo "  missing Clever store dependency: $package_name (sha256:$content_hash) under $store_dir" >&2
      missing_deps=1
    fi
  done
  if [ "$missing_deps" -ne 0 ]; then
    die "missing tools/icon_gen Clever registry dependencies in $store_dir; run scripts/fetch-icon-gen-deps.sh (or \`cd tools/icon_gen && clever-pkg fetch\`)"
  fi
  note "tools/icon_gen registry store ok: ${#ICON_GEN_STORE_DEPS[@]} packages in $store_dir"
}

step_fmt() {
  local timeout_seconds file_list count
  timeout_seconds=$(step_timeout fmt 300)
  file_list="$log_dir/fmt-files.lst"
  write_file_list "$file_list" clvr .
  count=$(count_nul_entries "$file_list")
  [ "$count" -gt 0 ] || die "no .clvr files found"
  note "clever fmt --check on $count files"
  xargs -0 timeout --kill-after=30 "$timeout_seconds" "$CLEVER" fmt --check <"$file_list"
}

step_check() {
  local timeout_seconds file_list count check_logs failures
  timeout_seconds=$(step_timeout check 300)
  file_list="$log_dir/check-files.lst"
  write_file_list "$file_list" clvr "${CHECK_ROOTS[@]}"
  count=$(count_nul_entries "$file_list")
  [ "$count" -gt 0 ] || die "no .clvr files found under ${CHECK_ROOTS[*]}"
  note "clever check on $count files under ${CHECK_ROOTS[*]} (jobs=$check_jobs, timeout=${timeout_seconds}s each)"
  check_logs="$log_dir/check"
  mkdir -p -- "$check_logs"
  # shellcheck disable=SC2016  # worker expands its own variables
  CHECK_LOGS=$check_logs CHECK_TIMEOUT=$timeout_seconds xargs -0 -n 1 -P "$check_jobs" bash -c '
      log="$CHECK_LOGS/$(printf "%s" "$1" | tr "/" "_").log"
      if timeout --kill-after=30 "$CHECK_TIMEOUT" "$CLEVER" check "$1" >"$log" 2>&1 </dev/null; then
        exit 0
      else
        status=$?
        touch "$log.failed"
        { echo "FAIL (exit $status): clever check $1"; sed "s/^/    /" "$log"; } >&2
        exit 1
      fi' _ <"$file_list" \
    || {
      failures=$(find "$check_logs" -name '*.failed' | wc -l)
      die "clever check failed ($failures of $count files; logs in $check_logs)"
    }
  note "clever check: $count files ok"
}

step_codec() {
  local timeout_seconds codec_logs test_json law_json checks_log law_name
  timeout_seconds=$(step_timeout codec 300)
  codec_logs="$log_dir/codec"
  mkdir -p -- "$codec_logs"

  timeout --kill-after=30 "$timeout_seconds" "$CLEVER" check codec/src/lib.clvr \
    >"$codec_logs/check.log" 2>&1 </dev/null \
    || {
      echo "verify: clever check codec/src/lib.clvr failed:" >&2
      sed 's/^/    /' "$codec_logs/check.log" >&2
      die "codec check failed"
    }
  note "codec check ok: $(head -n 1 -- "$codec_logs/check.log")"

  test_json="$codec_logs/unit-test.json"
  timeout --kill-after=30 "$timeout_seconds" "$CLEVER" test codec/src/lib.clvr \
    --law "codec raw encode and decode round trip" --json >"$test_json" 2>"$codec_logs/unit-test.err" </dev/null \
    || {
      echo "verify: codec unit test failed:" >&2
      cat -- "$test_json" "$codec_logs/unit-test.err" >&2
      die "codec unit test failed"
    }
  verify_clever_test_json test "codec raw encode and decode round trip" "$test_json" || {
    echo "verify: unexpected JSON result from codec unit test:" >&2
    cat -- "$test_json" >&2
    die "codec unit test did not report ok"
  }
  note "codec unit test ok: codec raw encode and decode round trip"

  for law_name in fluentIconZigZagRoundTrip fluentIconVerbCoordCountEven; do
    law_json="$codec_logs/law-$law_name.json"
    timeout --kill-after=30 "$timeout_seconds" "$CLEVER" test codec/src/lib.clvr \
      --law "$law_name" --n 100 --json >"$law_json" 2>"$codec_logs/law-$law_name.err" </dev/null \
      || {
        echo "verify: codec law test '$law_name' failed:" >&2
        cat -- "$law_json" "$codec_logs/law-$law_name.err" >&2
        die "codec law test '$law_name' failed"
      }
    verify_clever_test_json law "$law_name" "$law_json" || {
      echo "verify: unexpected JSON result from codec law '$law_name':" >&2
      cat -- "$law_json" >&2
      die "codec law test '$law_name' did not report ok with accepted inputs"
    }
    note "codec law ok: $law_name"
  done

  checks_log="$codec_logs/checks.log"
  check_zero_sites "codec zero-trap checks" codec/src/lib.clvr "$timeout_seconds" "$checks_log"
}

step_tests() {
  local timeout_seconds test_logs discovered_list
  timeout_seconds=$(step_timeout tests 300)
  test_logs="$log_dir/tests"
  mkdir -p -- "$test_logs"

  check_zero_sites "decoder zero-trap checks" src/decoder.clvr "$timeout_seconds" "$test_logs/decoder-checks.log"
  check_zero_sites "svg_emit zero-trap checks" src/svg_emit.clvr "$timeout_seconds" "$test_logs/svg-emit-checks.log"

  # Fail closed: every test file under tests/ and tools/icon_gen/tests/ must be mapped.
  declare -A mapped_test_files=()
  local entry workdir rel_file function_name repo_rel_file
  for entry in "${SMOKE_ENTRIES[@]}"; do
    read -r workdir rel_file function_name repo_rel_file <<<"$entry"
    [ -d "$repo_root/$workdir" ] || die "mapped smoke working directory is missing: $workdir"
    [ -f "$repo_root/$workdir/$rel_file" ] || die "mapped smoke file is missing: $workdir/$rel_file"
    [ -f "$repo_root/$repo_rel_file" ] || die "mapped smoke file is missing: $repo_rel_file"
    grep -qF "fun $function_name(" "$repo_root/$repo_rel_file" \
      || die "entry $function_name not found in $repo_rel_file"
    mapped_test_files[$repo_rel_file]=1
  done
  discovered_list="$log_dir/test-files.lst"
  write_file_list "$discovered_list" clvr tests tools/icon_gen/tests
  local discovered_count
  discovered_count=$(count_nul_entries "$discovered_list")
  [ "$discovered_count" -gt 0 ] \
    || die "no test .clvr files discovered under tests/ and tools/icon_gen/tests/"
  declare -A discovered_test_files=()
  local unmapped=0 discovered_file
  while IFS= read -r -d '' discovered_file; do
    discovered_test_files[$discovered_file]=1
    if [ -z "${mapped_test_files[$discovered_file]:-}" ]; then
      echo "verify: unmapped test file $discovered_file: add it to SMOKE_ENTRIES in scripts/verify.sh" >&2
      unmapped=1
    fi
  done <"$discovered_list"
  [ "$unmapped" -eq 0 ] || die "unmapped test files detected"
  local missing_discovered=0
  for entry in "${SMOKE_ENTRIES[@]}"; do
    read -r _ _ _ repo_rel_file <<<"$entry"
    if [ -z "${discovered_test_files[$repo_rel_file]:-}" ]; then
      echo "verify: expected mapped test file $repo_rel_file was not discovered under tests/ or tools/icon_gen/tests/" >&2
      missing_discovered=1
    fi
  done
  [ "$missing_discovered" -eq 0 ] || die "expected mapped test files missing from discovery"

  note "running ${#SMOKE_ENTRIES[@]} offline smoke suites (jobs=$check_jobs, timeout=${timeout_seconds}s each)"
  local smoke_spec_list="$test_logs/smoke-entries.lst"
  printf '%s\n' "${SMOKE_ENTRIES[@]}" >"$smoke_spec_list"
  # shellcheck disable=SC2016  # worker expands its own variables
  SMOKE_REPO_ROOT=$repo_root SMOKE_LOGS=$test_logs SMOKE_TIMEOUT=$timeout_seconds \
    xargs -P "$check_jobs" -L 1 bash -c '
      workdir=$1 rel_file=$2 function_name=$3 repo_rel_file=$4
      stdout_log="$SMOKE_LOGS/$function_name.out"
      stderr_log="$SMOKE_LOGS/$function_name.err"
      started=$(date +%s)
      set +e
      ( cd -- "$SMOKE_REPO_ROOT/$workdir" && timeout --kill-after=30 "$SMOKE_TIMEOUT" "$CLEVER" run "$rel_file" "$function_name" ) \
        >"$stdout_log" 2>"$stderr_log" </dev/null
      status=$?
      set -e
      elapsed=$(( $(date +%s) - started ))
      if [ "$status" -eq 0 ] && { printf "1" | cmp -s - "$stdout_log" || printf "1\n" | cmp -s - "$stdout_log"; }; then
        verdict="PASS"
      elif [ "$status" -eq 124 ] || [ "$status" -eq 137 ]; then
        verdict="FAIL (timeout after ${SMOKE_TIMEOUT}s)"
      elif [ "$status" -ne 0 ]; then
        verdict="FAIL (exit $status)"
      else
        verdict="FAIL (printed '\''$(head -c 200 -- "$stdout_log" | tr "\n" "|")'\'', expected '\''1'\'')"
      fi
      printf "%s %s %ss %s\n" "$function_name" "$repo_rel_file" "$elapsed" "$verdict" >"$SMOKE_LOGS/$function_name.result"
      echo "$verdict  $function_name ($repo_rel_file, ${elapsed}s)"
      exit 0
    ' _ <"$smoke_spec_list" \
    || die "smoke worker pool failed"

  local failed=0 result_file elapsed verdict
  for entry in "${SMOKE_ENTRIES[@]}"; do
    read -r _ _ function_name repo_rel_file <<<"$entry"
    result_file="$test_logs/$function_name.result"
    if [ ! -f "$result_file" ]; then
      echo "  FAIL (no result)  $function_name ($repo_rel_file)" >&2
      failed=$((failed + 1))
      continue
    fi
    read -r _ _ elapsed verdict <"$result_file"
    if [ "$verdict" != "PASS" ]; then
      failed=$((failed + 1))
      echo "  FAIL  $function_name ($repo_rel_file, $elapsed): $verdict" >&2
      echo "    --- stdout (last 20 lines) ---" >&2
      tail -n 20 -- "$test_logs/$function_name.out" | sed 's/^/    /' >&2
      echo "    --- stderr (last 20 lines) ---" >&2
      tail -n 20 -- "$test_logs/$function_name.err" | sed 's/^/    /' >&2
    fi
  done
  [ "$failed" -eq 0 ] || die "$failed of ${#SMOKE_ENTRIES[@]} smoke suites failed (logs in $test_logs)"
  note "all ${#SMOKE_ENTRIES[@]} offline smoke suites passed"
}

# ---- driver --------------------------------------------------------------------------------

if [ "${1:-}" = "--list" ]; then
  echo "core: ${CORE_STEPS[*]}"
  exit 0
fi

steps=("$@")
if [ "${#steps[@]}" -eq 0 ]; then steps=("${CORE_STEPS[@]}"); fi
for step in "${steps[@]}"; do
  case " ${CORE_STEPS[*]} " in
    *" $step "*) ;;
    *) die "unknown step '$step' (scripts/verify.sh --list)" ;;
  esac
done

for variable in CLEVER_TOOLCHAIN CLEVER_TOOLCHAIN_VERSION CLEVER_STD; do
  if [ -n "${!variable+set}" ]; then
    note "ignoring $variable=${!variable} (the pin in clever-toolchain applies)"
    unset "$variable"
  fi
done

if [ -n "${CLEVER_CACHE:-}" ] && [[ $CLEVER_CACHE != /* ]]; then
  if command -v realpath >/dev/null 2>&1; then
    CLEVER_CACHE=$(realpath -m -- "$caller_dir/$CLEVER_CACHE")
  else
    CLEVER_CACHE=$caller_dir/$CLEVER_CACHE
  fi
  export CLEVER_CACHE
fi

# Non-destructive log directory: when CUJU_ICONS_VERIFY_LOG_DIR is set, always create a fresh
# unique run subdirectory inside it so pre-existing files (including check/ or bin/) are never
# deleted or modified.
keep_logs=1
if [ -n "${CUJU_ICONS_VERIFY_LOG_DIR:-}" ]; then
  log_parent=$(cd -- "$caller_dir" && mkdir -p -- "$CUJU_ICONS_VERIFY_LOG_DIR" && cd -- "$CUJU_ICONS_VERIFY_LOG_DIR" && pwd -P) \
    || die "cannot create CUJU_ICONS_VERIFY_LOG_DIR '$CUJU_ICONS_VERIFY_LOG_DIR'"
  log_dir=$(mktemp -d "$log_parent/verify-run.XXXXXX") \
    || die "cannot create run directory under '$log_parent'"
else
  log_dir=$(cd -- "$caller_dir" && temporary=$(mktemp -d "${TMPDIR:-/tmp}/cuju-icons-verify.XXXXXX") && cd -- "$temporary" && pwd -P) \
    || die "cannot create temporary log directory under '${TMPDIR:-/tmp}'"
  keep_logs=0
fi

CLEVER=$(resolve_clever) || die "no usable clever toolchain found"
mkdir -p -- "$log_dir/bin"
ln -sfn -- "$CLEVER" "$log_dir/bin/clever"
CUJU_CLEVER_BIN=$CLEVER
PATH="$log_dir/bin:$PATH"
export CLEVER CUJU_CLEVER_BIN PATH
note "clever: $CLEVER (and \`clever\` on PATH via $log_dir/bin)"

note "steps: ${steps[*]}; logs in $log_dir"
for step in "${steps[@]}"; do
  echo
  echo "==> $step"
  started=$(date +%s)
  set +e
  ( set -e; "step_$step" )
  status=$?
  set -e
  if [ "$status" -ne 0 ]; then
    echo "verify: step '$step' FAILED (exit $status) after $(( $(date +%s) - started ))s (logs in $log_dir)" >&2
    exit 1
  fi
  echo "<== $step ok ($(( $(date +%s) - started ))s)"
done

echo
note "all steps passed: ${steps[*]}"
if [ "$keep_logs" -eq 0 ]; then rm -rf -- "$log_dir"; fi
