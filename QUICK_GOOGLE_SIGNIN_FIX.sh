#!/bin/bash
# Quick fix untuk Google Sign-In di APK release

echo "╔══════════════════════════════════════════════════════════════════╗"
echo "║                                                                  ║"
echo "║        🔐 GOOGLE SIGN-IN FIX - AUTO SCRIPT                      ║"
echo "║                                                                  ║"
echo "╚══════════════════════════════════════════════════════════════════╝"
echo ""

# Get SHA-1
echo "📋 Your SHA-1 Fingerprint:"
echo ""
keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android 2>/dev/null | grep SHA1
echo ""
echo "════════════════════════════════════════════════════════════════════"
echo ""
echo "✅ NEXT STEPS:"
echo ""
echo "1. Copy SHA-1 di atas"
echo "2. Buka: https://console.firebase.google.com"
echo "3. Project Settings → Your apps → Android"
echo "4. Add fingerprint → Paste SHA-1"
echo "5. Download google-services.json baru"
echo "6. Replace di: android/app/google-services.json"
echo "7. Run: flutter clean && flutter build apk --release"
echo ""
echo "════════════════════════════════════════════════════════════════════"
