# Cut — Calorie & Macro Tracker

**Cut** is a no-fuss calorie tracker built with Flutter. Tell it a bit about yourself, pick a goal (cut, maintain or bulk), and it works out your daily calorie target. After that, logging a meal takes a few seconds: search for a food or scan a barcode, then enter how many grams you ate.

The food database is built with **Filipino food** in mind: ulam, silog staples, street food, local canned goods, chips and fast-food favorites sit alongside the usual chicken breast and oats.

## Features

- **Personalized daily target**: calculated from your weight, height, age, gender and goal.
- **Fast food logging**
  - Search a built-in list of ~300 foods, with shortcuts like `jollibee`, `mang inasal`, `century`, `sardinas` and `piattos`.
  - Scan a product barcode, looked up on [Open Food Facts](https://world.openfoodfacts.org/).
- **Macros**: carbs, fats and protein are tracked for every entry. When a food is missing macro data, the app estimates it from the calories and the type of food.
- **Water tracking**: log your water against a 2,000 ml daily goal.
- **Daily ring dashboard**: an animated progress ring shows calories eaten against calories left, and changes when you go over.
- **History**: the log resets at midnight, and you can pick a date to look back at past days.
- **Allergy profile**: saves your allergies, chosen from presets or typed in.
- **Local-first, with cloud sync**: everything is saved on the device. Sign in with email or Google (Firebase) to back up your profile, food log, water and history, and restore them on another device. Changes made offline are uploaded later. As a guest, your data stays on the device.

## How it works

### Daily calorie target

Cut uses the **Mifflin–St Jeor** equation to estimate your BMR, multiplies it by a light activity factor, then adjusts for your goal:

| Goal     | Target                 |
| -------- | ---------------------- |
| Cut      | maintenance − 450 kcal |
| Maintain | maintenance            |
| Bulk     | maintenance + 300 kcal |

```
BMR         = 10 × weight(kg) + 6.25 × height(cm) − 5 × age + (5 if male, −161 if female)
maintenance = BMR × 1.35
```

The result is kept between 1,200 and 4,200 kcal. The formula is in `dailyTargetProvider` in [lib/providers/calorie_provider.dart](cut_app/lib/providers/calorie_provider.dart).

### Calories per entry

```dart
calories = (calPer100 / 100) * gramsEaten
```

Find the food's kcal per 100 g (from search or a barcode), weigh your portion, and Cut does the rest.

## Tech stack

- **Flutter** + **Riverpod** for state management
- **SharedPreferences** for local storage
- **Firebase Auth** (email + Google Sign-In) and **Cloud Firestore** for sync
- **mobile_scanner** for barcode scanning
- **Open Food Facts API** for looking up barcodes

## Project structure

```
cut_app/lib/
├── main.dart                        # Entry point: Firebase init, routing, midnight reset
├── firebase_options.dart            # Generated Firebase config
├── models/
│   ├── cloud_data.dart              # What is stored in the cloud
│   ├── food_entry.dart              # FoodEntry model (calories + macros)
│   └── user_profile.dart            # Profile: body stats, goal mode, allergies
├── providers/
│   ├── account_provider.dart        # Sign-in, sign-out and background sync
│   └── calorie_provider.dart        # Log, water, profile, daily target, current day
├── screens/
│   ├── onboarding_screen.dart       # First-run profile setup
│   ├── login_screen.dart            # Sign in / continue as guest
│   ├── main_nav_screen.dart         # Bottom nav: Home / Add / Profile
│   ├── home_screen.dart             # Dashboard: ring, macros, water, log, history
│   ├── add_food_screen.dart         # Search, barcode, live calorie preview
│   ├── barcode_scanner_screen.dart  # Camera barcode scanner
│   └── profile_screen.dart          # Edit profile, account, sign in/out
├── services/
│   ├── storage_service.dart         # Per-day history, profile, unsynced changes
│   ├── cloud_sync_service.dart      # Firestore push/pull
│   ├── food_lookup_service.dart     # Built-in food database + aliases
│   ├── barcode_lookup_service.dart  # Open Food Facts lookup
│   └── macro_estimator.dart         # Estimates macros from calories + food type
├── theme/
│   └── app_colors.dart              # Shared colors
├── utils/
│   └── day_key.dart                 # Key for storing a day
└── widgets/
    ├── calorie_ring.dart            # Animated circular progress ring
    ├── food_log_item.dart           # Log entry card
    ├── labeled_field.dart           # Shared text fields
    ├── profile_form.dart            # Form used by setup and the Profile tab
    └── section_card.dart            # Card container
```

## Getting started

1. **Install dependencies**
   ```
   cd cut_app
   flutter pub get
   ```

2. **Firebase (optional)**
   The app already contains a generated `firebase_options.dart`. To use your own Firebase project, run `flutterfire configure`. If Firebase fails to start, Cut keeps working offline and skips sign-in.

   Publish the security rules in `firestore.rules`, so that each user can only reach their own data:
   ```
   firebase deploy --only firestore:rules --project <your-project-id>
   ```

3. **Run**
   ```
   flutter run
   ```

4. **Test**
   ```
   flutter test
   ```

Fonts (Bebas Neue and DM Sans) are already in `cut_app/assets/fonts/` and registered in `pubspec.yaml`.
