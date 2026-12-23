#!/bin/sh
# Wraps the kernel make (KMAKE in .github/local/Makefile.local).
# prod: use LOITERIX_MODULE_SIGNING_KEY for module signing and check the final .config.
set -eu
cfg=src/.config

if [ "${LOITERIX_VARIANT:-dev}" = prod ]; then
	key=${LOITERIX_MODULE_SIGNING_KEY:-}
	if [ -z "$key" ] || [ ! -r "$key" ]; then
		echo "prod: set LOITERIX_MODULE_SIGNING_KEY to a readable PEM (certificate + private key)" >&2
		exit 1
	fi
	key="$(cd "$(dirname "$key")" && pwd)/$(basename "$key")"
	# Set the key before building in case .config was generated earlier.
	[ ! -f "$cfg" ] || src/scripts/config --file "$cfg" --set-str MODULE_SIG_KEY "$key"
fi

"$@"

[ "${LOITERIX_VARIANT:-dev}" = prod ] && [ -f "$cfg" ] || exit 0
src/scripts/config --file "$cfg" --set-str MODULE_SIG_KEY "$key"

fail=0
for o in DEBUG_FS DEVMEM KEXEC KPROBES COREDUMP AW_SERIAL_CONSOLE MAGIC_SYSRQ; do
	! grep -qx "CONFIG_$o=y" "$cfg" || { echo "prod: CONFIG_$o=y is forbidden" >&2; fail=1; }
done
for o in MODULE_SIG_FORCE DM_VERITY SECURITY_LOCKDOWN_LSM; do
	grep -qx "CONFIG_$o=y" "$cfg" || { echo "prod: CONFIG_$o=y is missing" >&2; fail=1; }
done
exit $fail
