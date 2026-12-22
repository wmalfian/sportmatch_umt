# SportMatch

An open **Malaysia-wide** sports matchmaking app built with **Flutter** and **Firebase**. Find local players, host matches at nearby courts or arenas, coordinate in live match chat, and get automatic 1-hour kickoff reminders.

---

## Key Features

- **Liquid Glass UI (Light & Dark Mode)**: Custom frosted glass design system (`lib/theme/app_theme.dart`, `lib/widgets/liquid_glass.dart`) with smooth radial-gradient ambient backgrounds and a floating navigation dock.
- **Discovery, Map View & Distance**:
  - Search by title/sport/venue, filter by **Anytime / Today / Tomorrow**, hide full games, and sort by **Newest**, **Oldest**, **Soonest**, **Latest**, or **Open Slots**.
  - Toggle between **List View** and **Map View** to browse pinned matches near you with live distance badges (`350 m`, `1.4 km`).
- **Host & Edit Matches**:
  - One-tap **Popular Venues** presets across Malaysia or custom Google Maps location picker.
  - Skill level (*Casual*, *Beginner*, *Competitive*) and setting (*Outdoor*, *Indoor*) tags.
  - Hosts can edit match details or remove players; past matches support one-tap **Play Again**.
- **Social, Waitlist, Reminders & Moderation**:
  - Live **In-Match Group Chat** (`matches/{id}/messages`).
  - One-tap **Share Match** invite (WhatsApp/Telegram-ready with Google Maps link).
  - **Waitlist** notifications when a full match gets an open slot.
  - **1-Hour Local Match Reminders** (`flutter_local_notifications`, works on Firebase Spark plan).
  - **Google Sign-In**, **Email Verification**, **Report Match/User**, **Block User**, **Privacy & Terms**, and **In-App Account Deletion**.
- **Spark-Plan Friendly Avatars**: Compresses profile photos and stores them as compact Base64 data URIs directly in Firestore (`lib/widgets/user_avatar.dart`).
- **Observability & CI**: Firebase Crashlytics, Firebase Analytics, offline connectivity banner (`connectivity_plus`), and GitHub Actions CI (`.github/workflows/flutter.yml`).

---

## Getting Started

1. **Install dependencies**:
   ```bash
   flutter pub get
   ```
2. **Run static analysis & tests**:
   ```bash
   flutter analyze
   flutter test
   ```
3. **Run on device**:
   ```bash
   flutter run
   ```
   *(Optional)* Pass a custom Maps API key at build time:
   ```bash
   flutter run --dart-define=GOOGLE_MAPS_API_KEY=YOUR_KEY
   ```

---

## Firebase Deployment

Deploy Firestore security rules and composite indexes:
```bash
firebase deploy --only firestore:rules,firestore:indexes
```

*(Optional, requires Firebase Blaze plan)* Deploy Cloud Functions for lock-screen FCM push notifications:
```bash
cd functions && npm install && cd ..
firebase deploy --only functions
```

---

## Production Release Checklist (Google Play / App Store)

1. Update `applicationId` and `namespace` in `android/app/build.gradle.kts` from `com.example.sportmatch_umt` to your own reverse-domain ID (e.g. `my.sportmatch.app`), then replace `android/app/google-services.json`.
2. Configure a release `.jks` signing keystore in `android/app/build.gradle.kts`.
3. Add your SHA-1 fingerprint and enable **Google** in **Firebase Console → Authentication → Sign-in method**.
4. Enable **Firebase App Check** (Play Integrity) in Firebase Console.
5. Build the release App Bundle:
   ```bash
   flutter build appbundle --release
   ```
