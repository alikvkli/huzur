#!/bin/sh
set -eu

output=$1
shift
temporary="$output.tmp"
{
    printf 'import Foundation\n\nlet embeddedSeed: [BundleKind: Data] = [\n'
    for input do
        name=${input##*/}
        printf '    .%s: Data(base64Encoded: "' "${name%.json}"
        /usr/bin/base64 < "$input" | /usr/bin/tr -d '\n'
        printf '")!,\n'
    done
    printf '    .announcements: Data("{\\"items\\":[]}".utf8),\n]\n'
} > "$temporary"
/bin/mv "$temporary" "$output"
