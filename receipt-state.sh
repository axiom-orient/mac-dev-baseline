# Sourced by the public front ends. No I/O or binding lookup merely by sourcing.
STATE="$HOME/Library/Application Support/MacDevBaseline-public-v1"
UID_NOW=$(/usr/bin/id -u)
LOCK=""
die(){ printf '%s\n' "$*" >&2;exit 1; }
owner_console(){
  [ "$(/usr/bin/uname -s)" = Darwin ] && [ "$UID_NOW" != 0 ] || die 'Use your macOS login account, not sudo.'
  [ "$(/usr/bin/stat -f %u /dev/console)" = "$UID_NOW" ] || die 'No matching console user. Nothing applied.'
}
owned_dir(){ [ -d "$1" ] && [ ! -L "$1" ] && [ "$(/usr/bin/stat -f %u "$1")" = "$UID_NOW" ]; }
private_dir(){ owned_dir "$1" && [ "$(/usr/bin/stat -f %Lp "$1")" = 700 ]; }
owner_file(){ [ -f "$1" ] && [ ! -L "$1" ] && [ "$(/usr/bin/stat -f %u "$1")" = "$UID_NOW" ] && [ "$(/usr/bin/stat -f %Lp "$1")" = 600 ]; }
is_uuid(){
  [ "${#1}" -eq 36 ] && case "$1" in *[!0-9a-fA-F-]*) return 1;; *) :;; esac &&
    printf '%s\n' "$1" | /usr/bin/grep -Eq '^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$'
}
is_digest(){ [ "${#1}" -eq 64 ] && case "$1" in *[!0-9a-f]*) return 1;; *) return 0;; esac; }
valid_id(){
  case "$1:$2" in finder3:finder3.????????|theme3:theme3.????????) :;;
    *:restore.*|*:theme.*|*:finder2.*|*:theme2.*) die 'This receipt belongs to a different format. No migration or settings changes.';;
    *) die 'Invalid or wrong-kind public restore ID. No changes.';;
  esac
  case "${2#*.}" in *[!A-Za-z0-9]*) die 'Invalid public receipt ID.';; esac
}
lock_state(){
  # new may initialize public storage; existing never creates anything if the receipt/state is missing.
  case "$1" in new|existing) :;; *) die 'Invalid state mode.';; esac
  owner_console
  if [ -z "${TEST_ROOT:-}" ];then
    owned_dir "$HOME" && owned_dir "$HOME/Library" && owned_dir "$HOME/Library/Application Support" || die 'Unsafe state parent.'
  fi
  if [ ! -e "$STATE" ];then
    [ "$1" = new ] && [ ! -L "$STATE" ] || die 'No authenticated public state at this location. No settings changed.'
    /bin/mkdir -m 700 "$STATE" || die 'Cannot create private public state.'
  fi
  private_dir "$STATE" || die 'State must belong to you, be private (700), and not be a link.'
  /bin/mkdir -m 700 "$STATE/lock" 2>/dev/null || die 'An operation or unfinished lock exists. No settings were changed by this invocation.'
  LOCK="$STATE/lock"
  if [ ! -e "$STATE/local-id" ]; then
    [ "$1" = new ] && [ ! -L "$STATE/local-id" ] || die 'No public installation marker.'
    (set -C; /usr/bin/uuidgen >"$STATE/local-id") || die 'Cannot create the public installation marker.'
  fi
  owner_file "$STATE/local-id" && is_uuid "$(/bin/cat "$STATE/local-id")" || die 'Invalid public installation marker.'
}
unlock(){ if [ -n "$LOCK" ];then /bin/rmdir "$LOCK";LOCK="";fi; }
new_receipt(){
  case "$1" in finder3|theme3) :;; *) die 'Unknown receipt scope.';; esac
  [ "$LOCK" = "$STATE/lock" ] || die 'Missing receipt lock.'
  # Compute before allocating a receipt or changing any settings. Digest input never goes to stdout.
  rr_nonce=$(/usr/bin/uuidgen); is_uuid "$rr_nonce" || die 'Cannot obtain a receipt nonce.'
  rr_fp=$("$kit/receipt-binding" "$rr_nonce") || die 'Local Mac/account unavailable; nothing applied.'
  is_digest "$rr_fp" || die 'Invalid local binding; nothing applied.'
  RECEIPT=$(/usr/bin/mktemp -d "$STATE/$1.XXXXXXXX");private_dir "$RECEIPT" || die 'Unsafe receipt directory.'
  /bin/cat "$STATE/local-id" >"$RECEIPT/local-id"
  printf '%s\n' '3' >"$RECEIPT/schema";printf '%s\n' "$1" >"$RECEIPT/kind"
  printf '%s\n' "$rr_nonce" >"$RECEIPT/nonce";printf '%s\n' "$rr_fp" >"$RECEIPT/binding"
  unset rr_nonce rr_fp
}
checked_receipt(){
  valid_id "$1" "$2"; private_dir "$STATE" && private_dir "$STATE/$2" || die 'V2 receipt not found; no changes.'
  lock_state existing; RECEIPT="$STATE/$2"
  private_dir "$RECEIPT" || die 'Not a private public receipt.'
  for rr_name in schema kind local-id nonce binding;do owner_file "$RECEIPT/$rr_name" || die 'Missing/unsafe public receipt metadata. No settings changed.';done
  [ "$(/bin/cat "$RECEIPT/schema")" = '3' ] && [ "$(/bin/cat "$RECEIPT/kind")" = "$1" ] &&
    /usr/bin/cmp -s "$STATE/local-id" "$RECEIPT/local-id" || die 'Wrong public installation, kind, or schema. No settings changed.'
  rr_nonce=$(/bin/cat "$RECEIPT/nonce");rr_saved=$(/bin/cat "$RECEIPT/binding")
  is_uuid "$rr_nonce" && is_digest "$rr_saved" || die 'Invalid binding fields. No settings changed.'
  rr_fp=$("$kit/receipt-binding" "$rr_nonce") || die 'Cannot verify this Mac/account. No settings changed.'
  is_digest "$rr_fp" && [ "$rr_fp" = "$rr_saved" ] || die 'This receipt does not match this Mac and account. No settings changed.'
  unset rr_nonce rr_saved rr_fp
}
