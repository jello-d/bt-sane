#!/bin/sh
# test/deps.t - `setup.sh deps` and the deps half of `check` (shared-notes
# _install-placement.md "setup.sh deps"). A provisioner reads exit 2 from an
# unknown verb as "not adopted" and any other failure as a broken package, so
# the usage exit is pinned here too.
set -eu
. "$(dirname "$0")/harness_lib"
harness_init deps
S=$HERE/setup.sh
. "$HERE/lib/deps_lib"
# Every run is a scratch one: check and install never see the live payload.
XDG_BIN_HOME=$T/local/bin XDG_DATA_HOME=$T/local/share
XDG_CONFIG_HOME=$T/config HOME=$T/home PREFIX=$T/local
export XDG_BIN_HOME XDG_DATA_HOME XDG_CONFIG_HOME HOME PREFIX

# --- deps: the validated list, no option, and the usage exit ---------------
_o=$(sh "$S" deps) || fail "setup.sh deps failed"
[ "$_o" = "$(deps_lines < "$HERE/share/deps")" ] \
  || fail "deps did not print the validated share/deps"
[ -n "$_o" ] || fail "deps printed nothing"
_rc=0; sh "$S" deps --system >/dev/null 2>&1 || _rc=$?
[ "$_rc" = 1 ] || fail "deps took an option (exit $_rc)"
_rc=0; sh "$S" no-such-verb >/dev/null 2>&1 || _rc=$?
[ "$_rc" = 2 ] || fail "an unknown verb exited $_rc, not the usage exit 2"

# --- check: runtime missing FAILs, test missing WARNs, optional unprobed ----
L=$T/list
printf 'runtime cmd sh dash\nruntime cmd no-such-r pkg-r\n' > "$L"
printf 'test cmd no-such-t pkg-t\noptional cmd no-such-o pkg-o\n' >> "$L"
_o=$(BT_SANE_DEPS_LIST=$L sh "$S" check 2>&1) || :
case $_o in *"[FAIL] missing runtime dep: cmd no-such-r (install pkg-r)"*) ;;
  *) fail "a missing runtime dep was not a FAIL naming pkg-r: $_o" ;; esac
case $_o in *"[WARN] missing test dep: cmd no-such-t (install pkg-t)"*) ;;
  *) fail "a missing test dep was not a WARN naming pkg-t: $_o" ;; esac
case $_o in *no-such-o*) fail "an optional dep was probed: $_o" ;; esac
printf 'runtime deb x y\n' > "$L"
_o=$(BT_SANE_DEPS_LIST=$L sh "$S" check 2>&1) || :
case $_o in *"unknown kind 'deb'"*"[FAIL] list is malformed"*) ;;
  *) fail "a malformed list was not named: $_o" ;; esac

# --- the VERDICT, against a clean install ----------------------------------
# A clean scratch install passes its check, and a runtime miss alone must
# turn it red: an exit asserted on a broken install says nothing.
sh "$S" install >/dev/null 2>&1 || fail "scratch install failed"
printf 'runtime cmd sh dash\ntest cmd no-such-t pkg-t\n' > "$L"
_rc=0; BT_SANE_DEPS_LIST=$L sh "$S" check >"$T/c" 2>&1 || _rc=$?
[ "$_rc" = 0 ] || fail "a clean install with its deps present failed:
$(cat "$T/c")"
grep -q '\[OK\]   1 runtime and test deps present; 0 optional' "$T/c" \
  || fail "a good list was not counted: $(cat "$T/c")"
printf 'runtime cmd no-such-r pkg-r\n' > "$L"
_rc=0; BT_SANE_DEPS_LIST=$L sh "$S" check >/dev/null 2>&1 || _rc=$?
[ "$_rc" != 0 ] || fail "a runtime miss did not fail an otherwise clean check"

pass "verb, usage exit, check, clean-install verdict"
