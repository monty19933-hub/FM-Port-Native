#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 3 ]; then
  echo "Usage: $0 import|export SOURCE DESTINATION" >&2
  exit 2
fi

operation=$1
source_file=$2
destination=$3

case "$operation" in
  import|export) ;;
  *) echo "Operation must be import or export" >&2; exit 2 ;;
esac

if [ ! -f "$source_file" ]; then
  echo "Memory card not found: $source_file" >&2
  exit 2
fi

size=$(stat -f '%z' "$source_file" 2>/dev/null || stat -c '%s' "$source_file")
if [ "$size" -ne 131072 ]; then
  echo "Expected a raw 128 KiB PS1 memory card; got $size bytes" >&2
  exit 3
fi

destination_dir=$(dirname "$destination")
mkdir -p "$destination_dir"
temporary=$(mktemp "$destination_dir/.fm-memory-card.XXXXXX")
trap 'rm -f "$temporary"' EXIT
cp "$source_file" "$temporary"

source_hash=$(shasum -a 256 "$source_file" | awk '{print $1}')
destination_hash=$(shasum -a 256 "$temporary" | awk '{print $1}')
if [ "$source_hash" != "$destination_hash" ]; then
  echo "Memory-card copy verification failed" >&2
  exit 4
fi
mv -f "$temporary" "$destination"
trap - EXIT

echo "$operation complete: $destination"
echo "sha256: $destination_hash"
