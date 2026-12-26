#!/bin/sh
# This test invokes the real entry point from a temporary copy. No writes use real app domains.
set -eu
umask 077
PATH=/usr/bin:/bin:/usr/sbin:/sbin; export PATH
LC_ALL=C; export LC_ALL

die(){ printf 'FAIL: %s\n' "$*" >&2; exit 1; }
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
if [ "$(/usr/bin/uname -s)" != Darwin ]; then echo 'SKIP: macOS tools required.'; exit 77; fi
if [ "$(/usr/bin/id -u)" = 0 ]; then echo 'SKIP: run as an unprivileged macOS user.'; exit 77; fi
tmp=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/macdev-regression.XXXXXXXX")
domain="com.example.macdev.regression.$(/usr/bin/uuidgen)"
cleanup(){
  # Delete only the fresh test domain and work folder, not arbitrary defaults or files.
  case "$domain" in com.example.macdev.regression.*) /usr/bin/defaults delete "$domain" >/dev/null 2>&1 || :;; esac
  case "${tmp##*/}" in macdev-regression.????????) /bin/rm -rf -- "$tmp";; esac
}
trap cleanup EXIT
trap 'exit 130' INT HUP TERM
kit="$tmp/kit"; prefs="$tmp/prefs"
HOME="$tmp/home"; export HOME
state="$HOME/Library/Application Support/MacDevBaseline-public-v1"
mkdir -p "$kit" "$prefs" "$HOME/Library/Application Support"
for file in mac-dev mac-dev-setup.sh receipt-state.sh terminal-theme.sh terminal-preferences.js; do
  [ -f "$root/$file" ] && [ ! -L "$root/$file" ] || die "missing or linked $file"
  /bin/cp -p "$root/$file" "$kit/$file"
done

# Exact textual seams are checked before invoking any operation. Only this throwaway copy is altered.
# Local console authorization and device/account identity are synthesized for headless hosts.
# Real macOS defaults still stores all fixture values.
/usr/bin/awk '
  /^owner_console\(\)[[:space:]]*\{/ { if (++n!=1) exit 2; print "owner_console(){ :; }"; skip=1; next }
  skip && $0=="}" { skip=0; next }
  !skip { print }
  END { if(n!=1 || skip) exit 2 }
 ' "$kit/receipt-state.sh" >"$tmp/receipt" || die 'console isolation seam changed'
 /bin/cat "$tmp/receipt" >"$kit/receipt-state.sh"
 /usr/bin/awk -v p="$prefs" '
  /^FINDER=com\.apple\.finder; GLOBAL=NSGlobalDomain$/ {
    if (++n!=1) exit 2
    printf "FINDER=\"%s/finder.plist\"; GLOBAL=\"%s/global.plist\"\n", p,p; next
  }
  { print }
  END { if(n!=1) exit 2 }
 ' "$kit/mac-dev-setup.sh" >"$tmp/finder" || die 'Finder isolation seam changed'
 /bin/cat "$tmp/finder" >"$kit/mac-dev-setup.sh"
 /usr/bin/awk -v d="$domain" '
  /domain="com\.apple\.Terminal"/ {gsub(/domain="com\.apple\.Terminal"/, "domain=\"" d "\""); n++}
  { print }
  END { if(n!=1) exit 2 }
 ' "$kit/terminal-preferences.js" >"$tmp/terminal" || die 'Terminal isolation seam changed'
 /bin/cat "$tmp/terminal" >"$kit/terminal-preferences.js"
cat >"$kit/receipt-binding" <<'IDENTITY'
#!/bin/sh
set -eu
IFS= read -r host <"$HOME/synthetic-host"
IFS= read -r account <"$HOME/synthetic-account"
printf 'synthetic regression only\n%s\n%s\n%s\n' "$host" "$account" "$1" | /usr/bin/shasum -a 256 | /usr/bin/cut -c 1-64
IDENTITY
chmod 700 "$kit/receipt-binding"
printf 'host-a\n' >"$HOME/synthetic-host"
printf 'account-a\n' >"$HOME/synthetic-account"

call(){ "$kit/mac-dev" "$@"; }
save(){ call "$@" >"$tmp/out" 2>"$tmp/err" || { /bin/cat "$tmp/out" "$tmp/err" >&2; die "$*"; }; }
reject(){
  needle=$1; shift
  if call "$@" >"$tmp/out" 2>"$tmp/err"; then die "unexpected success: $*"; fi
  /usr/bin/grep -iEq "$needle" "$tmp/out" "$tmp/err" || { /bin/cat "$tmp/out" "$tmp/err" >&2; die "incorrect refusal: $*"; }
}
receipt(){
  id=$(/usr/bin/grep -Eo "$1\\.[A-Za-z0-9]{8}" "$tmp/out" | /usr/bin/sort -u)
  case "$id" in "$1".????????) :;; *) die 'expected one restore identifier';; esac
}
readval(){ /usr/bin/defaults read "$1" "$2" 2>/dev/null || printf 'absent'; }
expect(){
  seen=$(readval "$1" "$2")
  [ "$seen" = "$3" ] || die "unexpected fixture value for $2: $seen"
}
expect_noop(){
  /usr/bin/grep -iq 'no changes' "$tmp/out" || die 'second apply was not a no-op'
  [ "$(/usr/bin/find "$state" -maxdepth 1 -type d -name "$1.*" | /usr/bin/wc -l | /usr/bin/tr -d ' ')" = 1 ] ||
    die 'second apply created another receipt'
}

g="$prefs/global.plist"; f="$prefs/finder.plist"
for db in "$g" "$f"; do /usr/bin/plutil -create xml1 -o "$db" -- "$db"; done
/usr/bin/defaults write "$f" ShowPathbar -bool false
/usr/bin/defaults write "$f" Untouched -string sentinel
save finder plan
/usr/bin/grep -q 'WOULD SET' "$tmp/out" || die 'Finder plan omitted intended change'
[ ! -e "$state" ] || die 'plan created a receipt directory'
save finder apply; receipt finder3; fid=$id
expect "$g" AppleShowAllExtensions 1; expect "$f" ShowPathbar 1; expect "$f" ShowStatusBar 0
save finder apply; expect_noop finder3
reject 'legacy|older|unsupported|different format' finder restore restore.ABCDEFGH
reject 'legacy|older|unsupported|different format' finder restore finder2.ABCDEFGH
for other in host account; do
  printf '%s-b\n' "$other" >"$HOME/synthetic-$other"
  reject 'match.*Mac|match.*account|binding|identity' finder restore "$fid"
  expect "$g" AppleShowAllExtensions 1; expect "$f" ShowPathbar 1; expect "$f" ShowStatusBar 0
  printf '%s-a\n' "$other" >"$HOME/synthetic-$other"
done
# Record integrity failure and a changed live value both stop before any writes.
binding=$(cat "$state/$fid/binding"); echo invalid >"$state/$fid/binding"
reject 'binding|invalid|malformed' finder restore "$fid"
printf '%s\n' "$binding" >"$state/$fid/binding"
expect "$g" AppleShowAllExtensions 1
/usr/bin/defaults write "$f" ShowStatusBar -bool true
reject 'conflict|changed|managed' finder restore "$fid"
expect "$g" AppleShowAllExtensions 1; expect "$f" ShowPathbar 1; expect "$f" ShowStatusBar 1
/usr/bin/defaults write "$f" ShowStatusBar -bool false
save finder restore "$fid"
expect "$g" AppleShowAllExtensions absent; expect "$f" ShowPathbar 0; expect "$f" ShowStatusBar absent
expect "$f" Untouched sentinel
echo 'PASS: Finder apply, idempotence, restore, isolation, legacy, mismatched identity, corrupt receipt and conflicts.'

def='Default Window Settings'; startup='Startup Window Settings'
/usr/bin/defaults write "$domain" Untouched -string sentinel
save terminal presets
/usr/bin/grep -Eq '(^|[^[:alnum:]])Pro([^[:alnum:]]|$)' "$tmp/out" || die 'Apple Pro preset unavailable'
save terminal plan Pro
/usr/bin/grep -qx 'READY' "$tmp/out" || die 'Terminal plan omitted ready state'
[ -z "$(/usr/bin/find "$state" -maxdepth 1 -type d -name 'theme3.*' -print)" ] || die 'plan unexpectedly created a Terminal receipt'
save terminal apply Pro; receipt theme3; tid=$id
expect "$domain" "$def" Pro; expect "$domain" "$startup" Pro
save terminal apply Pro; expect_noop theme3
reject 'legacy|older|unsupported|different format' terminal restore theme.ABCDEFGH
reject 'legacy|older|unsupported|different format' terminal restore theme2.ABCDEFGH
/usr/bin/defaults write "$domain" "$startup" -string Custom
reject 'conflict|changed|refus' terminal restore "$tid"
expect "$domain" "$def" Pro; expect "$domain" "$startup" Custom
/usr/bin/defaults write "$domain" "$startup" -string Pro
save terminal restore "$tid"
expect "$domain" "$def" absent; expect "$domain" "$startup" absent
expect "$domain" "Window Settings" absent; expect "$domain" Untouched sentinel
# A user can edit Basic without renaming it. Change an innocuous non-title field in the test table.
save terminal apply Basic
/usr/bin/osascript -l JavaScript -e '
  ObjC.import("Foundation");
  function run(a) {
    if (!/^com\.example\.macdev\.regression\.[A-Fa-f0-9-]{36}$/.test(a[0])) throw Error("Not a test domain.");
    const u=$.NSUserDefaults.alloc.initWithSuiteName($(a[0])), k=$("Window Settings"),
      t=u.objectForKey(k).mutableCopy, p=t.objectForKey($("Basic")).mutableCopy;
    p.setObjectForKey($(2.75),$("FontWidthSpacing"));
    t.setObjectForKey(p,$("Basic")); u.setObjectForKey(t,k);
    if (!u.synchronize) throw Error("Fixture not persisted.");
  }
' "$domain"
reject 'current preset.*edited|custom|unverified' terminal plan Pro
reject 'current preset.*edited|custom|unverified' terminal apply Pro
expect "$domain" "$def" Basic; expect "$domain" "$startup" Basic
echo 'PASS: Terminal native test domain, preset selection, idempotence, restore, legacy, conflicts and edited Basic.'
