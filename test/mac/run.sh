#!/bin/sh
# Builds the Mac parts into small programs: one clicks every kind of link in the message view, the
# other connects to real mail servers without signing in.
set -eu
cd "$(dirname "$0")/../.."
out=$(mktemp -d)
flags="-std=c23 -fobjc-arc -Wall -Wextra -Wno-unused-parameter"
cc $flags -framework AppKit -framework WebKit -framework Quartz -framework ServiceManagement -framework UserNotifications -o "$out/reader" mac/bloodmail.m test/mac/reader_test.m
cc $flags -framework Foundation -o "$out/net" test/mac/net_test.m
"$out/reader" 2> "$out/errors" || { cat "$out/errors"; exit 1; }
if grep -a "reader failed\|js: " "$out/errors"; then exit 1; fi
"$out/net"
