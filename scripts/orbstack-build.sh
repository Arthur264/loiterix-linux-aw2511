#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

export DOCKER_HOST="unix://${HOME}/.orbstack/run/docker.sock"

usage() {
	echo "Usage: $0 [build|deb|clean] [--variant dev|prod]   # defaults: build dev" >&2
	echo "       $0 reset-cache         # wipe volume build/ccache state" >&2
	exit 1
}

format_duration() {
	local s=$1
	printf '%02d:%02d:%02d' $((s / 3600)) $(((s % 3600) / 60)) $((s % 60))
}

cmd="${1:-build}"
variant="${LOITERIX_VARIANT:-dev}"
if [ "${2:-}" = "--variant" ]; then
	variant="${3:-}"
elif [ $# -gt 1 ]; then
	usage
fi
case "$variant" in
	dev|prod) ;;
	*) echo "Invalid variant '$variant' (dev|prod)" >&2; exit 1 ;;
esac
export LOITERIX_VARIANT="$variant"

run_args=(--rm --build -e "LOITERIX_VARIANT=$variant")
if [ "$variant" = prod ] && [ "$cmd" != reset-cache ]; then
	key="${LOITERIX_MODULE_SIGNING_KEY:-}"
	[ -f "$key" ] || { echo "prod: set LOITERIX_MODULE_SIGNING_KEY to the module signing key PEM" >&2; exit 1; }
	# The repo is mounted read-only; mount the key's directory so the container can read it.
	run_args+=(-v "$(cd "$(dirname "$key")" && pwd -P):/run/loiterix-keys:ro"
		-e "LOITERIX_MODULE_SIGNING_KEY=/run/loiterix-keys/$(basename "$key")")
fi

case "$cmd" in
	build|deb|clean|distclean)
		start_time=$(date +%s)
		rm -rf out
		mkdir -p out
		BUILD_CMD="$cmd" docker compose run "${run_args[@]}" kernel-builder
		ls -lh out
		elapsed=$(( $(date +%s) - start_time ))
		echo "Build time: $(format_duration "$elapsed")"
		;;
	reset-cache)
		docker compose down --volumes --remove-orphans
		echo "Removed kernel-build volume (objects + ccache)."
		;;
	-h|--help|help) usage ;;
	*) usage ;;
esac
