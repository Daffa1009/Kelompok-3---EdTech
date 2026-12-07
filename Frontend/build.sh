#!/usr/bin/env bash
set -e

git clone https://github.com/flutter/flutter.git -b stable --depth 1 /tmp/flutter
export PATH="/tmp/flutter/bin:$PATH"

flutter config --no-analytics
flutter pub get
flutter build web --release \
  --dart-define="API_BASE_URL=https://backend-production-dfc77ac9.up.railway.app/api" \
  --dart-define="AGORA_APP_ID=aa85a45279114d2b91976cf3780e7b89"