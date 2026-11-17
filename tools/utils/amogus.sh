#!/bin/bash
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../lib/init.sh"
cd "$REPO_DIR"

if [ -z "$1" ]; then
    cowsay -f ./data/cowsay/amogus.cow "When imposter is sus."
else
    cowsay -f ./data/cowsay/amogus.cow "$1"
fi
