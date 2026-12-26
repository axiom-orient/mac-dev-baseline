#!/bin/sh
# mac-dev-baseline: Finder — user-only Finder preferences. No installs, network, sudo or relaunch.
set -eu
PATH=/usr/bin:/bin:/usr/sbin:/sbin; export PATH
LC_ALL=C; export LC_ALL
umask 077
MODE=${1:-audit}
kit=$(CDPATH= cd -- "$(dirname -- "$0")" && /bin/pwd -P)
. "$kit/receipt-state.sh"
FINDER=com.apple.finder; GLOBAL=NSGlobalDomain
FAIL_RUN=""; TEST_ROOT=""
keys(){
  case "$1" in
    1) DOMAIN=$GLOBAL; KEY=AppleShowAllExtensions; WANT=true;;
    2) DOMAIN=$FINDER; KEY=ShowPathbar; WANT=true;;
    3) DOMAIN=$FINDER; KEY=ShowStatusBar; WANT=false;;
    *) die 'Invalid setting.';;
  esac
}
# Refuse unreadable/unexpected types. A read failure is not generally the same thing as an unset key.
value(){
  if kind=$(/usr/bin/defaults read-type "$1" "$2" 2>&1); then
    case "$kind" in 'Type is boolean'|'Type is bool') :;; *) printf '%s\n' 'Unexpected preference type.' >&2; return 2;; esac
    v=$(/usr/bin/defaults read "$1" "$2") || return 2
    case "$v" in 1|true|TRUE|YES) echo true;; 0|false|FALSE|NO) echo false;; *) return 2;; esac
  else
    case "$kind" in *'Could not find key '*|*'does not exist'*|*'Domain '*not\ found*) echo absent;; *) printf '%s\n' 'Preference read failed; stopped.' >&2; return 2;; esac
  fi
}
put(){
  case "$3" in
    true|false) /usr/bin/defaults write "$1" "$2" -bool "$3";;
    absent) /usr/bin/defaults delete "$1" "$2";;
    *) return 2;;
  esac
}
unmanaged(){
  [ -n "$TEST_ROOT" ] && return 0
  /usr/bin/osascript -l JavaScript -e 'ObjC.import("Foundation"); function run(a){const u=$.NSUserDefaults.standardUserDefaults; const d=a[0],k=a[1];const ds=d==="NSGlobalDomain"?["NSGlobalDomain",".GlobalPreferences","com.apple.finder"]:[d,"NSGlobalDomain",".GlobalPreferences"];return ds.some(x=>!!u.objectIsForcedForKeyInDomain($(k),$(x)))?"managed":"free"}' "$1" "$2" 2>/dev/null | /usr/bin/grep -qx free
}
show(){
  printf 'Finder [stored value -> target; absent = inherited]:\n'
  for i in 1 2 3; do keys "$i"; c=$(value "$DOMAIN" "$KEY") || return 1; printf '  %s: %s -> %s\n' "$KEY" "$c" "$WANT"; done

}
rollback(){
  dir=$1; bad=0
  for i in 3 2 1; do
    [ -f "$dir/touched-$i" ] || continue
    keys "$i"; old=$(/bin/cat "$dir/before-$i")
    c=$(value "$DOMAIN" "$KEY") || { bad=1;continue; }
    [ "$c" != "$old" ] || continue
    if [ "$c" != "$WANT" ] || ! unmanaged "$DOMAIN" "$KEY"; then bad=1;continue; fi
    put "$DOMAIN" "$KEY" "$old" && [ "$(value "$DOMAIN" "$KEY")" = "$old" ] || bad=1
  done
  return "$bad"
}
cleanup(){
  rc=$?; trap - 0 HUP INT TERM
  if [ -n "$FAIL_RUN" ]; then
    if rollback "$FAIL_RUN"; then
      printf 'rolled-back\n' >"$FAIL_RUN/result" || :
      printf 'Apply failed; automatic rollback succeeded. Receipt retained: %s\n' "${FAIL_RUN##*/}" >&2
    else
      printf 'partially-applied\n' >"$FAIL_RUN/result" || :
      printf 'Apply and automatic rollback did not complete. Settings may be partially applied. Check audit, then: ./mac-dev finder restore %s\n' "${FAIL_RUN##*/}" >&2
    fi
  fi
  unlock || :
  if [ -n "$TEST_ROOT" ]; then
    # This directory is freshly mktemp-created by self-test. Never remove another directory.
    case "$TEST_ROOT" in "${TMPDIR:-/tmp}"/macdev-selftest.????????)
      if private_dir "$TEST_ROOT"; then /usr/bin/find "$TEST_ROOT" -depth -delete; fi;;
    esac
  fi
  exit "$rc"
}
trap cleanup 0
trap 'exit 130' HUP INT TERM
scan_targets(){
  fd_output=$1;changes=0;blocked=0
  for i in 1 2 3;do
    keys "$i"
    if ! c=$(value "$DOMAIN" "$KEY");then c=unknown; fd_status=BLOCKED;blocked=$((blocked+1))
    elif [ "$c" = "$WANT" ];then fd_status=MATCH
    elif unmanaged "$DOMAIN" "$KEY";then fd_status='WOULD SET';changes=$((changes+1))
    else fd_status=BLOCKED;blocked=$((blocked+1));fi
    if [ "$fd_output" = print ];then printf '%-10s %s: %s -> %s\n' "$fd_status" "$KEY" "$c" "$WANT";fi
  done
  [ "$blocked" -eq 0 ]
}
apply(){
  owner_console
  # A fresh, already-matching Mac needs no state directory or marker.
  for pass in preflight locked;do
    if [ "$pass" = locked ];then lock_state new;fi
    scan_targets quiet || die 'Finder is managed or unreadable. No settings changed; run ./mac-dev finder plan.'
    if [ "$changes" -eq 0 ];then echo 'No changes; no new backup.';unlock;return;fi
  done
  new_receipt finder3;run=$RECEIPT
  for i in 1 2 3; do keys "$i"; value "$DOMAIN" "$KEY" >"$run/before-$i" || die 'Backup failed.'; done
  printf 'Receipt: %s\n' "${run##*/}"; FAIL_RUN="$run"
  for i in 1 2 3; do
    keys "$i"; old=$(/bin/cat "$run/before-$i"); [ "$old" != "$WANT" ] || continue
    [ "$(value "$DOMAIN" "$KEY")" = "$old" ] && unmanaged "$DOMAIN" "$KEY" || die "Preference changed meanwhile: $KEY"
    : >"$run/touched-$i"; put "$DOMAIN" "$KEY" "$WANT" || die "Write failed: $KEY"
    [ "$(value "$DOMAIN" "$KEY")" = "$WANT" ] || die "Readback failed: $KEY"
  done
  printf '%s\n' 'complete' >"$run/result"; FAIL_RUN=""
  printf 'Applied and read back %s settings. Restore: ./mac-dev finder restore %s\n' "$changes" "${run##*/}"
  unlock
}
restore(){
  id=$1
  checked_receipt finder3 "$id";run=$RECEIPT
  for i in 1 2 3; do
    owner_file "$run/before-$i" || die 'Incomplete backup.'; old=$(/bin/cat "$run/before-$i")
    case "$old" in absent|true|false) ;; *) die 'Invalid backup state.';; esac
    [ -e "$run/touched-$i" ] || continue; owner_file "$run/touched-$i" || die 'Invalid backup.'
    keys "$i"; c=$(value "$DOMAIN" "$KEY") || die 'Cannot verify current setting.'
    if [ "$c" != "$old" ]; then [ "$c" = "$WANT" ] && unmanaged "$DOMAIN" "$KEY" || die "Conflicting or managed setting: $KEY"; fi
  done
  rollback "$run" || die "Restore did not complete; settings may be partially restored. Receipt retained: ./mac-dev finder restore $id"
  printf 'Restored keys changed by this run: %s\n' "$id"; unlock
}
testit(){
  TEST_ROOT=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/macdev-selftest.XXXXXXXX")
  STATE="$TEST_ROOT/state"; GLOBAL="$TEST_ROOT/global.plist"; FINDER="$TEST_ROOT/finder.plist"
  /usr/bin/plutil -create xml1 -o "$GLOBAL" -- "$GLOBAL"
  /usr/bin/plutil -create xml1 -o "$FINDER" -- "$FINDER"
  /usr/bin/defaults write "$FINDER" ShowPathbar -bool false
  /usr/bin/defaults write "$FINDER" Untouched -string marker
  apply; target=$run
  apply
  [ "$(/usr/bin/find "$STATE" -maxdepth 1 -type d -name 'finder3.*' | /usr/bin/wc -l | /usr/bin/tr -d ' ')" = 1 ] || die 'Idempotency failed.'
  restore "${target##*/}"
  [ "$(value "$GLOBAL" AppleShowAllExtensions)" = absent ] && [ "$(value "$FINDER" ShowPathbar)" = false ] && [ "$(value "$FINDER" ShowStatusBar)" = absent ] && [ "$(/usr/bin/defaults read "$FINDER" Untouched)" = marker ] || die 'Restore or preservation failed.'
  echo 'PASS: apply, second apply, restore original/missing keys, unrelated preference preserved.'
}
case "$MODE" in
  audit|--check) [ "$#" -le 1 ] || die 'Usage: audit'; show;;
  plan) [ "$#" -eq 1 ] || die 'Usage: finder plan'; scan_targets print || exit 3;;
  apply) [ "$#" -eq 1 ] || die 'Usage: apply'; apply;;
  restore) [ "$#" -eq 2 ] || die 'Usage: restore <finder3.ID>'; restore "$2";;
  self-test) [ "$#" -eq 1 ] || die 'Usage: self-test'; testit;;
  *) die 'Usage: mac-dev-setup.sh [audit | plan | apply | restore <finder3.ID> | self-test]';;
esac
