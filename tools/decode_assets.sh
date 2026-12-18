#!/bin/sh
# 素材以 base64 文字檔存於 repo（assets/**/*.b64），使用前解碼還原。
set -e
cd "$(dirname "$0")/.."
for f in assets/art/*.b64 assets/audio/*.b64 assets/*.ttf.b64; do
  base64 -d "$f" > "${f%.b64}"
done
echo "assets decoded"
