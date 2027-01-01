#!/bin/sh
# Photos are stored as lossy WebP in the build (default: lossless, five times the download).
cd "$(dirname "$0")/../../foto/art" && sed -i 's/^compress\/mode=.*/compress\/mode=1/; s/^compress\/lossy_quality=.*/compress\/lossy_quality=0.88/' *.webp.import
