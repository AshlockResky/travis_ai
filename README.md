# TRAVIS AI

TRAVIS AI, powered by Ashlock AI, is a multi-domain digital and software technology assistant with advanced technology workflows, account sign-in, Chat and Engineer modes, STEP/CAD requests, image generation, GitHub code context, chat history, usage balances, and optional rewarded ads. Chat is the default; Engineer sends a server-validated mode so the backend can apply its dedicated inference settings. It does not show demo conversations or simulate successful model output.

The app display name is **TRAVIS AI**. Android and iOS builds generate a matching launcher icon: a cyan hexagon with a dark `T`, matching the in-app brand mark.

## What is connected

- Firebase Authentication handles email/password sign-up, sign-in, and password reset. The backend verifies Firebase ID tokens.
- Railway PostgreSQL stores chat history, account plans, daily credits, and deduplicated ad-reward transactions. The app does not use Firestore.
- Sign-in is gated by current Terms and Privacy acceptance. Users under 18 require active guardian email confirmation; adult-only model-improvement consent is optional and off by default. This MVP records that choice but has no active training pipeline.
- Privacy settings let adults withdraw model-improvement consent and request account deletion, which cancels a stored subscription, removes TRAVIS database records, and deletes the Firebase account.
- The backend calls separate Modal endpoints for chat, CAD/STEP generation, and image generation.
- Optional web context combines DuckDuckGo Instant Answers, Wikipedia summaries, arXiv abstracts, and Hacker News top stories concurrently. It returns up to 10 linked items with source-labeled context, not a full-web crawler. It doesn't rotate regions or evade provider blocks and is rate-limited per account.
- The optional assistant profile sends a user-entered name, optional self-described gender, and chosen form of address with each model request. TRAVIS never infers a title from gender.
- GitHub is an optional read-only connection. After the backend's GitHub App is configured, choose **Connect**, install it only on repositories you select, then choose one repository in chat to include a small amount of relevant code as context. TRAVIS does not write to repositories or create commits.
- Free accounts receive 10 chat/CAD requests and 1 image request per UTC day. A Google-verified rewarded ad adds 4 chat credits or 1 image credit. The app offers at most 3 image ad rewards per UTC day (4 images total including the daily free image); the backend must enforce the same cap for it to be tamper-resistant. Chat ad rewards have no daily cap.
- Native Android subscriptions use Google Play Billing; native iOS subscriptions use Apple In-App Purchase. Web subscriptions continue to use Stripe. The store product ID defaults to `travis_pro_monthly`.

Generated CAD is not certified engineering output. Review geometry and dimensions before manufacturing or relying on it.

## Required build configuration

Pass these public client settings with `--dart-define` or configure them as GitHub Actions repository variables/secrets:

| Define | Value |
| --- | --- |
| `TRAVIS_API_BASE_URL` | Public Railway API URL, with no trailing slash |
| `FIREBASE_API_KEY` | Firebase app's public API key |
| `FIREBASE_APP_ID` | Firebase app ID for the target platform (`FIREBASE_ANDROID_APP_ID` / `FIREBASE_IOS_APP_ID` in Actions) |
| `FIREBASE_MESSAGING_SENDER_ID` | Firebase project sender ID |
| `FIREBASE_PROJECT_ID` | Firebase project ID |
| `FIREBASE_STORAGE_BUCKET` | Optional Firebase storage bucket |
| `ADMOB_ANDROID_APP_ID` | Android AdMob app ID |
| `ADMOB_IOS_APP_ID` | iOS AdMob app ID |
| `ADMOB_ANDROID_CHAT_REWARDED_ID` | Android rewarded unit configured to grant item `chat_4`, amount `4` |
| `ADMOB_ANDROID_IMAGE_REWARDED_ID` | Android rewarded unit configured to grant item `image_1`, amount `1` |
| `ADMOB_IOS_CHAT_REWARDED_ID` | iOS rewarded unit configured to grant item `chat_4`, amount `4` |
| `ADMOB_IOS_IMAGE_REWARDED_ID` | iOS rewarded unit configured to grant item `image_1`, amount `1` |

Firebase and AdMob client identifiers are not server secrets. Never put a Firebase service-account JSON, Modal token, or Stripe secret in Flutter defines or this repository. Those belong in Railway's environment variables; see the backend repository README.

The Android package/bundle ID is `com.ashlock.travis_ai`, matching the supplied Firebase Android app configuration. Keep `google-services.json` out of Git; use its Android app ID and client values in the repository's existing Firebase Actions settings. The Android API key is client configuration, not a Firebase Admin or Google Play service-account credential; restrict its API usage in Google Cloud.

The backend also requires SMTP sender credentials and a public HTTPS API base URL to activate under-18 accounts. Without working email delivery, guardian-required accounts remain locked. Store subscription product ID, Google Play service-account credentials/package name, and App Store Connect API credentials/bundle ID must be configured on the backend; see the backend repository README.

Use the Firebase app ID registered for each platform. For local builds, supply the values explicitly, for example:

```sh
flutter run \
  --dart-define=TRAVIS_API_BASE_URL=https://YOUR_RAILWAY_API \
  --dart-define=FIREBASE_API_KEY=YOUR_FIREBASE_API_KEY \
  --dart-define=FIREBASE_APP_ID=YOUR_PLATFORM_FIREBASE_APP_ID \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=YOUR_SENDER_ID \
  --dart-define=FIREBASE_PROJECT_ID=YOUR_PROJECT_ID
```

The app remains in a setup state until Firebase client settings are supplied. Without AdMob IDs, sign-in and the app can still run, but rewarded ads are disabled. Android and iOS need separate AdMob app and ad-unit IDs. Configure the server-side verification callback for each rewarded ad unit as `https://YOUR_RAILWAY_API/ads/ssv`; the backend verifies Google's signed callback and only then adds credits.

## Android and iOS builds

The GitHub Actions workflow creates platform scaffolding and uploads an Android debug APK, an Android release AAB, and an iOS Simulator `.app`. The AAB is a build artifact, not Play Store-ready: release signing requires your Android upload keystore. The simulator app is not installable on iPhones. An App Store IPA requires Apple signing certificates, provisioning profiles, and a configured Apple Developer team.

Before public release, set up Firebase Auth's email/password provider, configure AdMob rewarded units and SSV, deploy the Modal model endpoints, create the Google Play and Apple subscription product `travis_pro_monthly`, configure the store API credentials and server notifications, create the Stripe product/price and webhook for web checkout, and add platform signing credentials.
