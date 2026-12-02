#!/usr/bin/env bash
# Sync rolling skill dependencies declared in dependencies.json.
# Prints the resolved path to be-delusional/SKILL.md on stdout (diagnostics on stderr).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
VENDOR_DIR="${SKILL_DIR}/vendor/be-delusional"
STATE_FILE="${SKILL_DIR}/vendor/.sync-state.json"

REPO="DannyMac180/skills"
SUBPATH="be-delusional"
BRANCH="main"
TTL_SECONDS=86400
FORCE=0
OFFLINE=0
QUIET=0

usage() {
  cat >&2 <<'EOF'
Usage: sync-dependencies.sh [--force] [--offline] [--ttl SECONDS] [--quiet]

Resolves and updates the rolling `be-delusional` skill dependency
(DannyMac180/skills @ main). Prints the resolved SKILL.md path to stdout.
EOF
}

log() {
  if [[ "${QUIET}" -eq 0 ]]; then
    printf '[delusional-council:sync] %s\n' "$*" >&2
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --force|-f) FORCE=1; shift ;;
    --offline) OFFLINE=1; shift ;;
    --ttl) TTL_SECONDS="${2:?--ttl requires seconds}"; shift 2 ;;
    --quiet|-q) QUIET=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) log "Unknown argument: $1"; usage; exit 2 ;;
  esac
done

now_epoch() {
  date +%s
}

# Locate an existing installed sibling copy (skillshare or harness skills dir)
find_installed_skill() {
  local candidates=(
    "${SKILL_DIR}/../be-delusional/SKILL.md"
    "${HOME}/.config/skillshare/skills/be-delusional/SKILL.md"
    "${HOME}/.gemini/config/skills/be-delusional/SKILL.md"
    "${HOME}/.gemini/antigravity/global_skills/be-delusional/SKILL.md"
    "${HOME}/.claude/skills/be-delusional/SKILL.md"
    "${HOME}/.codex/skills/be-delusional/SKILL.md"
    "${HOME}/.config/opencode/skills/be-delusional/SKILL.md"
    "${HOME}/.omp/agent/skills/be-delusional/SKILL.md"
    "${HOME}/.pi/agent/skills/be-delusional/SKILL.md"
    "${HOME}/.dsh/skills/be-delusional/SKILL.md"
    "${HOME}/.hermes/skills/be-delusional/SKILL.md"
    "${HOME}/.agents/skills/be-delusional/SKILL.md"
  )
  local c
  for c in "${candidates[@]}"; do
    if [[ -f "${c}" ]]; then
      printf '%s\n' "$(cd "$(dirname "${c}")" && pwd)/$(basename "${c}")"
      return 0
    fi
  done
  return 1
}

read_state_field() {
  local field="$1"
  if [[ ! -f "${STATE_FILE}" ]] || ! command -v python3 >/dev/null 2>&1; then
    return 1
  fi
  python3 - "$STATE_FILE" "$field" <<'PY'
import json, sys
try:
    with open(sys.argv[1], "r", encoding="utf-8") as f:
        data = json.load(f)
    val = data.get(sys.argv[2], "")
    if val is not None and val != "":
        print(val)
except Exception:
    pass
PY
}

write_state() {
  local sha="$1"
  local source_mode="$2"
  local resolved_path="$3"
  local ts
  ts="$(now_epoch)"
  mkdir -p "$(dirname "${STATE_FILE}")"
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$STATE_FILE" "$sha" "$source_mode" "$resolved_path" "$ts" "$REPO" "$BRANCH" "$SUBPATH" <<'PY'
import json, sys
state_file, sha, mode, path, ts, repo, branch, subpath = sys.argv[1:9]
data = {
    "dependency": "be-delusional",
    "repo": repo,
    "branch": branch,
    "subpath": subpath,
    "commitSha": sha,
    "sourceMode": mode,
    "resolvedPath": path,
    "checkedAt": int(ts),
}
with open(state_file, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
PY
  fi
}

is_fresh() {
  if [[ "${FORCE}" -eq 1 ]]; then
    return 1
  fi
  local last_checked
  last_checked="$(read_state_field checkedAt || true)"
  if [[ -z "${last_checked}" ]]; then
    return 1
  fi
  local now delta
  now="$(now_epoch)"
  delta=$((now - last_checked))
  [[ "${delta}" -lt "${TTL_SECONDS}" ]]
}

fetch_remote_sha() {
  local api_url="https://api.github.com/repos/${REPO}/commits?path=${SUBPATH}&sha=${BRANCH}&per_page=1"
  local body=""
  if command -v gh >/dev/null 2>&1; then
    body="$(gh api "repos/${REPO}/commits?path=${SUBPATH}&sha=${BRANCH}&per_page=1" 2>/dev/null || true)"
  fi
  if [[ -z "${body}" ]] && command -v curl >/dev/null 2>&1; then
    body="$(curl -fsSL --connect-timeout 5 --max-time 10 \
      -H "Accept: application/vnd.github+json" \
      -H "User-Agent: delusional-council-skill" \
      "${api_url}" 2>/dev/null || true)"
  fi
  if [[ -z "${body}" ]] || ! command -v python3 >/dev/null 2>&1; then
    return 1
  fi
  python3 - "$body" <<'PY'
import json, sys
try:
    arr = json.loads(sys.argv[1])
    if isinstance(arr, list) and arr and isinstance(arr[0], dict) and arr[0].get("sha"):
        print(arr[0]["sha"])
except Exception:
    pass
PY
}

download_raw_vendor() {
  local sha="$1"
  local ref="${sha:-${BRANCH}}"
  local base_url="https://raw.githubusercontent.com/${REPO}/${ref}/${SUBPATH}"
  local tmp_dir
  tmp_dir="$(mktemp -d)"
  trap 'rm -rf "${tmp_dir}"' RETURN

  if ! command -v curl >/dev/null 2>&1; then
    return 1
  fi

  curl -fsSL --connect-timeout 5 --max-time 15 "${base_url}/SKILL.md" -o "${tmp_dir}/SKILL.md"
  # Validate downloaded file looks like a SKILL.md with frontmatter
  if ! head -n 1 "${tmp_dir}/SKILL.md" | grep -q '^---$'; then
    log "Downloaded SKILL.md failed frontmatter validation; aborting update."
    return 1
  fi
  curl -fsSL --connect-timeout 5 --max-time 15 "${base_url}/README.md" -o "${tmp_dir}/README.md" 2>/dev/null || true

  mkdir -p "${VENDOR_DIR}"
  mv "${tmp_dir}/SKILL.md" "${VENDOR_DIR}/SKILL.md"
  if [[ -f "${tmp_dir}/README.md" ]]; then
    mv "${tmp_dir}/README.md" "${VENDOR_DIR}/README.md"
  fi
  return 0
}

main() {
  local installed_path=""
  installed_path="$(find_installed_skill || true)"

  # Fast path: within TTL and a resolved copy exists
  if is_fresh; then
    if [[ -n "${installed_path}" ]]; then
      log "Up-to-date within TTL (${TTL_SECONDS}s): ${installed_path}"
      printf '%s\n' "${installed_path}"
      return 0
    elif [[ -f "${VENDOR_DIR}/SKILL.md" ]]; then
      log "Up-to-date within TTL (${TTL_SECONDS}s): ${VENDOR_DIR}/SKILL.md"
      printf '%s\n' "${VENDOR_DIR}/SKILL.md"
      return 0
    fi
  fi

  # Offline path: never fail if cached copy exists
  if [[ "${OFFLINE}" -eq 1 ]]; then
    if [[ -n "${installed_path}" ]]; then
      log "Offline mode: using installed ${installed_path}"
      printf '%s\n' "${installed_path}"
      return 0
    elif [[ -f "${VENDOR_DIR}/SKILL.md" ]]; then
      log "Offline mode: using vendored ${VENDOR_DIR}/SKILL.md"
      printf '%s\n' "${VENDOR_DIR}/SKILL.md"
      return 0
    fi
    log "Offline mode and no local copy of be-delusional found."
    return 1
  fi

  local cached_sha remote_sha
  cached_sha="$(read_state_field commitSha || true)"
  remote_sha="$(fetch_remote_sha || true)"

  # If remote SHA matches cached SHA and file exists, just refresh checkedAt
  if [[ -n "${remote_sha}" && "${remote_sha}" == "${cached_sha}" ]]; then
    if [[ -n "${installed_path}" ]]; then
      write_state "${remote_sha}" "installed" "${installed_path}"
      log "be-delusional already at latest rolling commit ${remote_sha:0:10}"
      printf '%s\n' "${installed_path}"
      return 0
    elif [[ -f "${VENDOR_DIR}/SKILL.md" ]]; then
      write_state "${remote_sha}" "vendor" "${VENDOR_DIR}/SKILL.md"
      log "be-delusional vendor copy already at latest commit ${remote_sha:0:10}"
      printf '%s\n' "${VENDOR_DIR}/SKILL.md"
      return 0
    fi
  fi

  local short_sha="${BRANCH}"
  if [[ -n "${remote_sha}" ]]; then
    short_sha="${remote_sha:0:10}"
  fi

  # Preferred update path if skillshare manages be-delusional
  if command -v skillshare >/dev/null 2>&1 && [[ -d "${HOME}/.config/skillshare/skills/be-delusional" ]]; then
    log "Pulling rolling update via skillshare (commit ${short_sha})..."
    if skillshare update be-delusional --global >/dev/null 2>&1; then
      skillshare sync >/dev/null 2>&1 || true
      installed_path="${HOME}/.config/skillshare/skills/be-delusional/SKILL.md"
      # Keep vendor mirror in sync for portable/non-skillshare harnesses
      if [[ -f "${installed_path}" ]]; then
        mkdir -p "${VENDOR_DIR}"
        cp "${installed_path}" "${VENDOR_DIR}/SKILL.md"
        [[ -f "${HOME}/.config/skillshare/skills/be-delusional/README.md" ]] && \
          cp "${HOME}/.config/skillshare/skills/be-delusional/README.md" "${VENDOR_DIR}/README.md"
        write_state "${remote_sha:-unknown}" "skillshare" "${installed_path}"
        log "Updated be-delusional via skillshare."
        printf '%s\n' "${installed_path}"
        return 0
      fi
    fi
  fi

  # Portable fallback: fetch raw files from GitHub into vendor/be-delusional
  log "Fetching rolling be-delusional from github.com/${REPO}@${short_sha}..."
  if download_raw_vendor "${remote_sha}"; then
    write_state "${remote_sha:-unknown}" "vendor-raw" "${VENDOR_DIR}/SKILL.md"
    log "Updated vendored be-delusional -> ${VENDOR_DIR}/SKILL.md"
    printf '%s\n' "${VENDOR_DIR}/SKILL.md"
    return 0
  fi

  # Graceful degradation on network error
  if [[ -n "${installed_path}" ]]; then
    log "Network check failed; falling back to installed ${installed_path}"
    printf '%s\n' "${installed_path}"
    return 0
  elif [[ -f "${VENDOR_DIR}/SKILL.md" ]]; then
    log "Network check failed; falling back to cached ${VENDOR_DIR}/SKILL.md"
    printf '%s\n' "${VENDOR_DIR}/SKILL.md"
    return 0
  fi

  log "ERROR: Unable to resolve be-delusional skill (no network and no local cache)."
  return 1
}

main
