---
description: Standard development workflows for the PeerLearn Flutter + Supabase app
---

# PeerLearn Developer Workflows

## 1. Run App Locally (Chrome)

1. Open a terminal in the project root `d:\peer2peer\my_app`
// turbo
2. Run the app on Chrome:
```
flutter run -d chrome
```
3. The app will launch at `localhost`. Hot reload with `r`, hot restart with `R`.

---

## 2. Add a New Feature

1. **Define the Supabase query/mutation** in `lib/services/supabase_service.dart`
   - Use the existing static method pattern
   - Always guard with `currentUser == null` check
   - Log errors with `debugPrint`

2. **Create the screen or widget** in `lib/screens/` (or `lib/widgets/`)
   - Follow the existing `StatefulWidget` + `_loadData()` + `setState` pattern
   - Show a `CircularProgressIndicator` while loading
   - Show error state with a Retry button

3. **Register a route** (if creating a new full screen) in `lib/main.dart`:
```dart
'/new_route': (context) => const NewScreen(),
```

4. **Navigate** from appropriate parent screens using `Navigator.pushNamed(context, '/new_route')`

// turbo
5. **Run lint check:**
```
flutter analyze
```

6. **Verify** by running `flutter run -d chrome`

---

## 3. Debug Lint Errors

// turbo
1. Run:
```
flutter analyze
```
2. Address each reported issue. Common fixes:
   - `use_null_aware_elements`: Replace `if (x != null) x!` with `?x` in collection literals
   - `prefer_const_constructors`: Add `const` where possible
   - `avoid_print`: Replace `print()` with `debugPrint()`

3. Re-run `flutter analyze` and confirm `No issues found.`

---

## 4. Update Supabase Keys

1. Open `lib/main.dart`
2. Update the `url` and `anonKey` values inside `Supabase.initialize(...)`:
```dart
await Supabase.initialize(
  url: 'YOUR_NEW_URL',
  anonKey: 'YOUR_NEW_ANON_KEY',
);
```
3. Save the file and hot-restart the app.

---

## 5. Build for Production (Web)

1. Ensure all lint errors are fixed (`flutter analyze`)
// turbo
2. Build the web release:
```
flutter build web --release
```
3. The output will be in `build/web/`. Deploy this folder to your hosting provider.

---

## 6. Add / Update a Supabase Table

1. Go to the Supabase dashboard → Table Editor
2. Create or modify the table schema
3. Set RLS policies:
   - `profiles`: SELECT for authenticated; INSERT/UPDATE for own row
   - `teaching_skills` / `learning_skills`: SELECT for all authenticated; INSERT/DELETE for own row
   - `session_requests`: SELECT / UPDATE for sender or receiver; INSERT for authenticated
4. Update `supabase_service.dart` with new query methods
5. Update related screens and models accordingly
