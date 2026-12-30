#!/bin/zsh
set -euo pipefail

if (( $# == 0 )); then
    print -u2 "Usage: scripts/notarize-dmg.sh <path-to-dmg> [more-dmgs...]"
    exit 1
fi

# Resolve every DMG path before changing directory or submitting to Apple so a
# missing file fails immediately instead of leaving other submissions in flight.
caller_pwd="$(pwd)"
dmg_paths=()
for argument in "$@"; do
    resolved="${argument}"
    if [[ "${resolved}" != /* ]]; then
        resolved="${caller_pwd}/${resolved}"
    fi
    if [[ ! -f "${resolved}" ]]; then
        print -u2 "Missing DMG: ${argument}"
        exit 1
    fi
    dmg_paths+=("${resolved}")
done

project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "${project_root}"

if [[ -z "${FANBAR_NOTARY_PROFILE:-}" ]]; then
    required_variables=(APPLE_ID APPLE_APP_PASSWORD APPLE_TEAM_ID)
    for variable_name in "${required_variables[@]}"; do
        if [[ -z "${(P)variable_name:-}" ]]; then
            print -u2 "Missing ${variable_name}; alternatively set FANBAR_NOTARY_PROFILE."
            exit 1
        fi
    done
fi

staple_retry_base_delay="${FANBAR_STAPLE_RETRY_DELAY:-30}"
if [[ "${staple_retry_base_delay}" != <-> ]]; then
    print -u2 "FANBAR_STAPLE_RETRY_DELAY must be a non-negative integer; found '${staple_retry_base_delay}'."
    exit 2
fi

# Each worker owns one active command. Waiting on a background PID lets
# zsh run the signal trap immediately even during a long notarytool wait.
run_tool() {
    local tool_status=0
    "$@" &
    tool_pid=$!
    wait "${tool_pid}" || tool_status=$?
    tool_pid=""
    return "${tool_status}"
}

stop_tool() {
    if [[ -n "${tool_pid}" ]]; then
        kill "${tool_pid}" 2>/dev/null || true
        wait "${tool_pid}" 2>/dev/null || true
    fi
}

notarize_one_dmg() {
    local dmg_path="$1"
    local tool_pid=""
    trap 'stop_tool; exit 130' INT
    trap 'stop_tool; exit 143' TERM

    # notarytool waits for Apple's automated review; stapling makes the ticket
    # available even when Gatekeeper cannot reach Apple's servers.
    if [[ -n "${FANBAR_NOTARY_PROFILE:-}" ]]; then
        # Recommended for local releases: credentials remain in Keychain instead
        # of being exported into the shell environment.
        run_tool xcrun notarytool submit "${dmg_path}" \
            --keychain-profile "${FANBAR_NOTARY_PROFILE}" \
            --wait
    else
        run_tool xcrun notarytool submit "${dmg_path}" \
            --apple-id "${APPLE_ID}" \
            --password "${APPLE_APP_PASSWORD}" \
            --team-id "${APPLE_TEAM_ID}" \
            --wait
    fi
    # Stapling fetches the accepted ticket from Apple's CloudKit service. GitHub's
    # macOS runners intermittently lose that connection (NSURLErrorDomain -1005,
    # stapler error 68), so retry with a growing delay instead of failing a
    # release whose notarization already succeeded.
    local staple_attempts=5
    for attempt in {1..${staple_attempts}}; do
        if run_tool xcrun stapler staple "${dmg_path}"; then
            break
        fi
        if (( attempt == staple_attempts )); then
            print -u2 "Stapling ${dmg_path} failed after ${staple_attempts} attempts."
            exit 1
        fi
        local delay=$(( attempt * staple_retry_base_delay ))
        print -u2 "Stapling failed (attempt ${attempt}/${staple_attempts}); retrying in ${delay}s."
        if (( delay > 0 )); then
            run_tool sleep "${delay}"
        fi
    done
    run_tool xcrun stapler validate "${dmg_path}"
    run_tool spctl --assess --type open --context context:primary-signature --verbose=2 "${dmg_path}"
    print "Notarized ${dmg_path}"
}

if (( ${#dmg_paths} == 1 )); then
    notarize_one_dmg "${dmg_paths[1]}"
    exit 0
fi

# Multiple DMGs are notarized concurrently so Apple's review wait overlaps
# instead of serializing across universal, arm64, and x86_64 images.
log_dir="$(mktemp -d)"
worker_pids=()
worker_logs=()
cleanup() {
    for pid in "${worker_pids[@]}"; do
        [[ -n "${pid}" ]] && kill "${pid}" 2>/dev/null || true
    done
    for pid in "${worker_pids[@]}"; do
        [[ -n "${pid}" ]] && wait "${pid}" 2>/dev/null || true
    done
    rm -rf "${log_dir}"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

for index in {1..${#dmg_paths}}; do
    dmg_path="${dmg_paths[${index}]}"
    log_file="${log_dir}/${index}.log"
    worker_logs+=("${log_file}")
    notarize_one_dmg "${dmg_path}" > "${log_file}" 2>&1 &
    worker_pids+=($!)
done

failed_dmgs=()
for index in {1..${#dmg_paths}}; do
    dmg_path="${dmg_paths[${index}]}"
    pid="${worker_pids[${index}]}"
    log_file="${worker_logs[${index}]}"
    worker_status=0
    wait "${pid}" || worker_status=$?
    worker_pids[${index}]=""
    print "=== Notarize ${dmg_path:t} ==="
    cat "${log_file}"
    if (( worker_status != 0 )); then
        failed_dmgs+=("${dmg_path}")
    fi
done

if (( ${#failed_dmgs} > 0 )); then
    print -u2 "Notarization failed for: ${failed_dmgs[*]}"
    exit 1
fi
