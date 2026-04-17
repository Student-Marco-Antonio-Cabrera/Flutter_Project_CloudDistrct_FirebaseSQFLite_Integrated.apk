# Flutter Cloud District SQFLITE Bug Fixes TODO

## 1. Dependencies & Setup
- Update pubspec.yaml: add connectivity_plus ^6.0.3
- Run: flutter pub get
- User: Get FB Client Token from FB Console → Settings → Basic → Client Token, add to strings.xml as <string name="facebook_client_token">[YOUR_TOKEN]</string>

## 2. Bug 1: Logout Navigation (trust BlocListener 100%)
- Edit lib/screens/profile_screen.dart: Remove manual Navigator.pushNamedAndRemoveUntil from _logout() (let app.dart BlocListener handle)

## 3. Connectivity Service
- Create lib/services/connectivity_service.dart (using connectivity_plus)

## 4. Bug 2: Enhanced Cart Offline + Auto-Sync
- Edit lib/providers/cart_provider.dart: Add ConnectivityService listener, queue offline mutations, sync on reconnect
- Edit lib/repositories/cart_repository.dart: Skip remote if offline, use queue

## 5. Bug 3: Social Login Fixes + Logging
- Edit lib/providers/auth_provider.dart: Add debugPrint(e) in signInWithGoogle/Facebook catch blocks
- Edit android/app/src/main/res/values/strings.xml: Add facebook_client_token
- Guide: cd android &amp;&amp; ./gradlew signingReport (SHA1 debug/release), add to Firebase Console Android app

## 6. Testing Commands
- flutter clean &amp;&amp; flutter pub get
- flutter build apk --debug
- Test: Airplane mode → add to cart (local OK) → reconnect → syncs to Firestore
- Test: Profile → Logout → redirects to login (no back)
- Test: Login screen Google/FB buttons (after config)

**Progress: 4/6 complete - Bug 3 social login (FB token + error logs)**
