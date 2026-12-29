#!/bin/zsh
# Run the Swift Testing suite on a CommandLineTools-only toolchain.
#
# On Xcode installs plain `swift test` works. On this machine only
# /Library/Developer/CommandLineTools is installed, and its Testing.framework
# is not on the default module search path, so pass -F and rpaths explicitly.
set -euo pipefail
cd "$(dirname "$0")/.."

DEV="$(xcode-select -p)/Library/Developer"
FRAMEWORKS="$DEV/Frameworks"
SWIFT_LIB="$(xcode-select -p)/usr/lib/swift/macosx"

if [[ -d "$FRAMEWORKS/Testing.framework" ]]; then
  exec swift test \
    -Xswiftc -F -Xswiftc "$FRAMEWORKS" \
    -Xlinker -rpath -Xlinker "$FRAMEWORKS" \
    -Xlinker -rpath -Xlinker "$DEV/usr/lib" \
    -Xlinker -rpath -Xlinker "$SWIFT_LIB"
else
  exec swift test
fi
