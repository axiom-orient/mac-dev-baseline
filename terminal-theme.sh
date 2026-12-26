#!/bin/sh
# Internal front end for mac-dev. Switch only Apple-provided stock Terminal presets.
set -eu
PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH
LC_ALL=C; export LC_ALL
umask 077
kit=$(CDPATH= cd -- "$(dirname -- "$0")" && /bin/pwd -P)
js(){ /usr/bin/osascript -l JavaScript "$kit/terminal-preferences.js" "$1" "${2:-}" "${3:-}"; }
usage(){ printf '%s\n' 'Use: ./mac-dev terminal [audit | presets | plan <Apple preset> | apply <Apple preset> | restore theme3.ID | self-test]' >&2; exit 2; }
mode=${1:-audit}
case "$mode" in
  audit|presets|self-test) [ "$#" -le 1 ] || usage; js "$mode"; exit ;;
  plan) [ "$#" -eq 2 ] && [ -n "$2" ] || usage
    d=$(js plan "$2") || exit 2;printf '%s\n' "$d"
    case "$d" in READY|ALREADY) exit 0;; HOLD:*) exit 3;; *) exit 1;; esac ;;
  apply|restore) [ "$#" -eq 2 ] && [ -n "$2" ] || usage ;;
  *) usage ;;
esac
. "$kit/receipt-state.sh"
marker=""
finish(){ rc=$?;trap - EXIT HUP INT TERM; if [ -n "$marker" ];then /bin/rm -f "$marker" || :;fi;unlock || :;exit "$rc"; }
trap finish EXIT
mark_write(){
  marker="$LOCK/terminal-request"
  (set -C;printf '%s:%s:%s' "$1" "${RECEIPT##*/}" "$$" >"$marker") || die 'Could not mark the verified request.'
}
trap 'exit 130' HUP INT TERM
owner_console
if [ "$mode" = apply ]; then
  decision=$(js plan "$2") || exit 1
  case "$decision" in
    ALREADY) printf '%s\n' 'No changes; no new receipt.'; exit ;;
    READY) ;;
    *) printf '%s\n' "$decision" >&2; exit 1 ;;
  esac
  lock_state new
  decision=$(js plan "$2") || exit 1
  case "$decision" in
    ALREADY) printf '%s\n' 'No changes; no new receipt.'; exit ;;
    READY) ;;
    *) printf '%s\n' "$decision" >&2; exit 1 ;;
  esac
  new_receipt theme3
  printf 'Receipt: %s. If an interruption prevents status output, check and recover with ./mac-dev terminal restore %s.\n' "${RECEIPT##*/}" "${RECEIPT##*/}"
  mark_write apply;js apply "$2" "$RECEIPT"
else
  checked_receipt theme3 "$2"
  owner_file "$RECEIPT/theme.json" || die 'No authenticated Terminal settings payload; no changes.'
  mark_write restore;js restore '' "$RECEIPT"
fi
