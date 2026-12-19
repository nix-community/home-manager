#!/usr/bin/env bash

set -euo pipefail

diag() {
  printf 1>&2 -- 'hm-activate-user: %s\n' "$*"
}

nop() {
  diag "${*}; nothing to do."
}

abort() {
  diag "${*}; aborting."
  return 1
}

bug() {
  diag "${*}; this is a bug in home-manager."
  return 1
}

if (( "$#" != 1 )); then
  bug "must be called with one argument but was called with $# arguments"
elif [[ -z "${HM_ACTIVATE_USER_DRIVER_VERSION:-}" ]]; then
  bug 'HM_ACTIVATE_USER_DRIVER_VERSION is undefined or empty'
elif [[ -z "${HM_ACTIVATE_USER_MAPPINGS_FILE:-}" ]]; then
  bug 'HM_ACTIVATE_USER_MAPPINGS_FILE is undefined or empty'
fi

sysuser="$1"
cuid="$(id -u "$sysuser" 2>/dev/null)" || :
uid="${cuid:-"${UID:-"${EUID:-}"}"}"

if [[ -z "${uid:-}" ]]; then
  abort "cannot identify UID for supplied user (\$(id -u)=${cuid:-'<undef>'} UID=${UID:-'<undef>'} EUID=${EUID:-'<undef>'})"
fi

# shellcheck disable=SC1090,SC2154
if ! source "$HM_ACTIVATE_USER_MAPPINGS_FILE"; then
  bug "failed to source HM_ACTIVATE_USER_MAPPINGS_FILE ${HM_ACTIVATE_USER_MAPPINGS_FILE}"
elif ! declare -p hmUsers &>/dev/null; then
  bug 'user-to-activation package mapping is undefined'
fi

# Take the fast path, if possible; otherwise, iterate over all home-manager
# users and try to find a UID match.
if [[ -n "$uid" ]] && declare -p hmUids &>/dev/null && [[ -n "${hmUids["$uid"]:-}" ]]; then
  activationPackage="${hmUids["$uid"]:-}"
fi

if [[ -n "$uid" ]] && [[ -z "${activationPackage:-}" ]]; then
  unset user
  for hmUser in "${!hmUsers[@]}"; do
    if hmUid="$(id -u "$hmUser" 2>/dev/null)" && [[ -n "$hmUid" ]] && [[ "$hmUid" = "$uid" ]]; then
      user="$hmUser"
      break
    fi
  done

  if [[ -z "${user:-}" ]]; then
    nop 'supplied user has no home-manager configuration'
    exit 0
  fi

  readonly activationPackage="${hmUsers["$user"]:-}"
fi

if [[ -z "${activationPackage:-}" ]]; then
  readonly activationPackage="${hmUsers["$sysuser"]:-}"
fi

if [[ -z "$activationPackage" ]]; then
  nop 'no activation package for this user'
elif ! [[ -d "$activationPackage" ]]; then
  abort "activation package ${activationPackage@Q} does not exist"
else
  readonly activationScript="${activationPackage}/activate"

  if ! [[ -e "$activationScript" ]]; then
    abort "activation script ${activationScript@Q} does not exist"
  elif ! [[ -f "$activationScript" ]]; then
    abort "activation script ${activationScript@Q} is not a regular file"
  elif ! [[ -x "$activationScript" ]]; then
    abort "activation script ${activationScript@Q} is not executable"
  else
    exec "${activationPackage}/activate" --driver-version "$HM_ACTIVATE_USER_DRIVER_VERSION"
  fi
fi
