# Cut — Calorie Tracker (Flutter)

A minimal calorie deficit tracker built with Flutter + Riverpod.

## Project Structure

```
lib/
├── main.dart                  # Entry point, ProviderScope setup
├── models/
│   └── food_entry.dart        # FoodEntry model + JSON serialization
├── services/
│   └── storage_service.dart   # SharedPreferences wrapper + auto daily reset
├── providers/
│   └── calorie_provider.dart  # Riverpod providers (log, totals, progress)
├── screens/
│   ├── home_screen.dart        # Main dashboard (ring, log list)
│   └── add_food_screen.dart    # Add food form with live calorie preview
└── widgets/
    ├── calorie_ring.dart       # Animated circular progress ring
    └── food_log_item.dart      # Individual log entry card
```

## Setup

1. **Add dependencies**
   ```
   flutter pub get
   ```

2. **Add fonts to pubspec.yaml**
   Download and add these to `assets/fonts/`:
   - Bebas Neue (https://fonts.google.com/specimen/Bebas+Neue)
   - DM Sans (https://fonts.google.com/specimen/DM+Sans)

   Then register them in pubspec.yaml:
   ```yaml
   flutter:
     fonts:
       - family: BebasNeue
         fonts:
           - asset: assets/fonts/BebasNeue-Regular.ttf
       - family: DMSans
         fonts:
           - asset: assets/fonts/DMSans-Regular.ttf
           - asset: assets/fonts/DMSans-Medium.ttf
             weight: 500
   ```

3. **Run**
   ```
   flutter run
   ```

## Daily Target

Your target is set to **2,119 kcal/day** based on your TDEE minus a 500 kcal deficit.
To change it, update `kDailyTarget` in `lib/providers/calorie_provider.dart`.

## How the Calorie Math Works

```dart
calories = (calPer100 / 100) * gramsEaten
```

Enter the food's kcal per 100g (from the nutrition label or Google),
weigh your portion on a gram scale, and the app calculates the rest.
