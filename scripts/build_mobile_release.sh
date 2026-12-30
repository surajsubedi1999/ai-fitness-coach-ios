#!/bin/bash
# Local archive only. Never submits a build or provisions a new identity.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os, sys, re
from pathlib import Path
sys.path.insert(0, 'ios/Tests')
from ReviewConfig import valid
errors = []
for name in ('FITNESS_API_BASE_URL', 'FITNESS_PRIVACY_URL', 'FITNESS_SUPPORT_URL'):
    url = os.getenv(name, '')
    path = '/api/' if name == 'FITNESS_API_BASE_URL' else '(/[A-Za-z0-9._~%/-]*)?'
    if not valid(url) or not re.fullmatch('https://[A-Za-z0-9.-]+(:[0-9]+)?' + path, url): errors.append(name)
for name in ('REPSPROUT_STORE_PASSWORD','REPSPROUT_KEY_PASSWORD','REPSPROUT_KEY_ALIAS','DEVELOPMENT_TEAM'):
    if not os.getenv(name): errors.append(name)
store = Path(os.getenv('REPSPROUT_UPLOAD_STORE', ''))
if not store.is_absolute() or not store.is_file(): errors.append('REPSPROUT_UPLOAD_STORE')
if errors: sys.exit('Release blocked. Missing or invalid: ' + ', '.join(errors))
PY
args=("FITNESS_API_BASE_URL=$FITNESS_API_BASE_URL" "FITNESS_PRIVACY_URL=$FITNESS_PRIVACY_URL" "FITNESS_SUPPORT_URL=$FITNESS_SUPPORT_URL")
(cd android && ./gradlew --no-daemon -P"${args[0]}" -P"${args[1]}" -P"${args[2]}" :app:lintRelease :app:bundleRelease)
unset REPSPROUT_STORE_PASSWORD REPSPROUT_KEY_PASSWORD REPSPROUT_KEY_ALIAS REPSPROUT_UPLOAD_STORE
archive="$HOME/Library/Developer/Xcode/Archives/RepSprout-$(date +%Y%m%d-%H%M%S).xcarchive"
xcodebuild -project ios/FitnessDailySwiftUI.xcodeproj -scheme FitnessDailySwiftUI -configuration Release -destination 'generic/platform=iOS' -archivePath "$archive" "DEVELOPMENT_TEAM=$DEVELOPMENT_TEAM" "${args[@]}" archive
app="$archive/Products/Applications/FitnessDailySwiftUI.app"
codesign --verify --strict "$app"
python3 ios/Tests/ReviewConfig.py "$app/Info.plist"
