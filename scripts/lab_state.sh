# shellcheck shell=bash
# Sourced by the cloud scripts. The receipt stays with the checkout that created the lab.
load_lab_owner() {
  local receipt=$1 command=$2 token
  if [[ ! -f $receipt && $command == deploy ]]; then
    mkdir -p "$(dirname "$receipt")"
    token=$("$(command -v python3 || command -v python)" -c 'import uuid; print(uuid.uuid4().hex)')
    if ! (umask 077; set -o noclobber; printf '%s\n' "$token" > "$receipt") 2>/dev/null; then
      [[ -f $receipt ]] || { echo "Cannot save the lab receipt." >&2; return 1; }
    fi
  fi
  if [[ ! -f $receipt ]]; then
    echo "No CLI lab receipt. Use the original checkout and the same cloud target and LAB_NAME." >&2
    return 1
  fi
  IFS= read -r owner < "$receipt"
  [[ $owner =~ ^[a-f0-9]{32}$ ]] || { echo "Invalid CLI lab receipt." >&2; return 1; }
}
