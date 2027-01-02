#!/bin/sh
# Photos are stored as lossy WebP in the build (default: lossless, five times the download).
cd "$(dirname "$0")/../../foto/art" && find . -name '*.webp.import' | xargs sed -i 's/^compress\/mode=.*/compress\/mode=1/; s/^compress\/lossy_quality=.*/compress\/lossy_quality=0.88/; s/^detect_3d\/compress_to=.*/detect_3d\/compress_to=0/'
