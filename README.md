# Tablet Alert (Mom & Dad Health Reminder)

An offline-first, elderly-friendly Android tablet application built with **Flutter** and **Dart** to help Mom and Dad manage daily medicines, 1-month/custom tablet supplies, prescription photos, automatic 6-day medicine end-date countdown notifications, and doctor checkup reminders.

---

## Features

- **100% Offline**: No backend, no Firebase, no cloud accounts. All records and prescription photos stay locally on the tablet.
- **Separate Profiles for Mom & Dad**: Instant switcher tabs with avatars and live pending dose counters.
- **Tablet-Friendly Purple & White UI**: Large touch targets, high-contrast typography, soft lavender/green/urgent-orange cards, and responsive layout for tablet landscape and portrait screens.
- **Daily / Weekly / Custom Medicine Schedules**:
  - Mark doses **Taken / Not Taken** with daily history persisted in Hive.
  - Quick **Tablet Supply / Purchase Duration** chips (**1 Week**, **15 Days**, **1 Month**, **2 Months**, **3 Months**) or custom Start/End dates.
- **Prescription Photo Management**:
  - Pick from **Gallery** or capture via **Camera**.
  - Copied to persistent app storage (`prescriptions/`) via `path_provider` so OS cache cleanup never deletes prescriptions.
  - Full-screen viewer with pinch-to-zoom, 90° rotate, replace, and delete actions.
- **Automatic Final 6-Day End-Date Notifications**:
  - Automatically schedules daily alerts for the final 6 days (`Only 5 days left.`, `Only 4 days left.`, `Only 3 days left.`, `Only 2 days left.`, `Only 1 day left.`, `Medicine ends today!`) including medicine name and parent name.
  - Never schedules past the end date, prevents duplicate alerts via deterministic 31-bit notification IDs, cancels old alerts on edit/delete, and reschedules cleanly on app startup/resume.
- **Doctor Checkup Reminders**:
  - Add, edit, and delete doctor/hospital checkups with automatic reminders **3 days before**, **1 day before**, and **on appointment day**.
- **Medicine Reminders Tab**:
  - Filterable upcoming alerts feed (`All`, `Medicine`, `Expiry`, `Checkup`).

---

## Project Structure

```text
lib/
  main.dart
  models/
    medicine.dart
    medicine_history.dart
    checkup.dart
  screens/
    home_screen.dart
    add_medicine_screen.dart
    add_checkup_screen.dart
    medicine_details_screen.dart
    prescription_view_screen.dart
  services/
    database_service.dart
    notification_service.dart
    image_service.dart
  widgets/
    dashboard_card.dart
    medicine_card.dart
    checkup_card.dart
  utils/
    date_utils.dart
    constants.dart
```

---

## Android Notification Configuration

To ensure scheduled local notifications work reliably offline across Android 13/14+ devices and reboots:

1. **Gradle Desugaring** (`android/app/build.gradle.kts`):
   - `isCoreLibraryDesugaringEnabled = true`
   - `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")`
   - `multiDexEnabled = true`
2. **Permissions** (`android/app/src/main/AndroidManifest.xml`):
   - `POST_NOTIFICATIONS` (Android 13+ runtime notification prompt)
   - `SCHEDULE_EXACT_ALARM` (exact alarm scheduling when permitted, with automatic fallback to `inexactAllowWhileIdle`)
   - `RECEIVE_BOOT_COMPLETED` and `VIBRATE`
   - `CAMERA` (for capturing prescription photos)
3. **Boot & Scheduled Receivers** (`android/app/src/main/AndroidManifest.xml`):
   - `com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver`
   - `com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver`

---

## Setup & Running

### Prerequisites
- Flutter SDK (`3.41.4` or compatible stable release)
- Android SDK & Java 17+

### Install Dependencies & Run Tests
```bash
flutter pub get
flutter analyze
flutter test
```

### Build Android Release APK
```bash
flutter build apk --release
```
The release APK is generated at:
`build/app/outputs/flutter-apk/app-release.apk`

---

## How to Use for a 1-Month Tablet Purchase

1. Tap **Add Medicine / Checkup** -> **Add Medicine**.
2. Choose **Mom** or **Dad**, enter the medicine name and dosage, and pick the reminder time.
3. Under **Tablet Supply / Purchase Duration**, tap **1 Month** (sets a 30-day schedule automatically from the Start Date, or adjust Start/End dates manually).
4. Optionally attach a **Prescription** photo from Camera or Gallery.
5. Tap **Save Medicine**. Daily dose reminders and the automatic **final 6-day countdown alerts** (`Only 5 days left.` down to `Medicine ends today!`) are scheduled right away.
