#!/bin/zsh
# Führt einen Bau aus und wartet vorher, bis kein anderer Album-Worktree baut.
# Beispiel: QA/mit-bausperre.sh xcodebuild -scheme Album … build-for-testing
set -eu
(( $# )) || { echo "Aufruf: QA/mit-bausperre.sh <Befehl> [Argumente]" >&2; exit 64; }
exec /usr/bin/lockf -k "$HOME/Library/Caches/album-xcodebuild.lock" "$@"
