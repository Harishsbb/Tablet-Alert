# Tablet Alert — Mom & Dad Health Reminder

![Flutter](https://img.shields.io/badge/Flutter-3.41-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.11-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![Hive](https://img.shields.io/badge/Hive-Local_DB-FFCA28?style=for-the-badge&logo=databricks&logoColor=black)
![Android](https://img.shields.io/badge/Android-7.0%2B-3DDC84?style=for-the-badge&logo=android&logoColor=black)
![Offline](https://img.shields.io/badge/Mode-100%25_Offline-6A1B9A?style=for-the-badge)
![Notifications](https://img.shields.io/badge/Alerts-Local_Notifications-FF6D00?style=for-the-badge)

![Tablet Alert App Preview](./docs/hero_banner.jpg)

A calm, offline-first Android mobile & tablet application designed to help families keep track of **Mom and Dad's daily medicines**, **multi-page prescriptions**, **monthly tablet refills**, and **doctor checkups**—without internet, logins, or complicated menus.

---

## Why Tablet Alert?

Managing elderly parents' medications shouldn't require cloud accounts or cluttered screens. **Tablet Alert** keeps everything stored privately on your own phone or tablet with large readable cards, separate profiles for **Mom** and **Dad**, and automatic reminders before tablets run out.

---

## Key Features

- **Separate Profiles for Mom & Dad**  
  Switch between **Mom** and **Dad** with one tap. Each parent has their own medicines, prescription pages, and doctor checkups.

- **Morning, Evening & Night Tablet Counts on the Dashboard**  
  See today's exact tablet count at a glance—how many tablets Mom or Dad needs in the **Morning**, **Evening**, and **Night**—alongside the next upcoming doctor checkup.

- **Multiple Times per Tablet**  
  Pick one, two, or all three time slots (**Morning**, **Afternoon / Evening**, and **Night**) for a single tablet and customize each clock time.

- **1-Month & Custom Tablet Supply Durations**  
  Bought a 1-month strip or a 15-day course? Tap **1 Week**, **15 Days**, **1 Month**, **2 Months**, or **3 Months** when adding a medicine and the end date is calculated automatically.

- **Automatic 6-Day Refill Countdown Alerts**  
  Never run out of important medicines unexpectedly. During the final 6 days before a medicine ends, the app automatically sends daily countdown reminders:
  - *5 days left* → *"Only 5 days left."*
  - *4 days left* → *"Only 4 days left."*
  - *3 days left* → *"Only 3 days left."*
  - *2 days left* → *"Only 2 days left."*
  - *1 day left* → *"Only 1 day left."*
  - *End date* → *"Medicine ends today!"*

- **One Multi-Page Prescription Per Person (Images & PDF)**  
  Upload Mom's or Dad's prescription **once** on the Home screen—whether it is **1 or more photos** or an **inserted `.pdf` document**. Select multiple photos from the Gallery, snap photos with the Camera, or **Insert PDF**, swipe between pages, zoom in, rotate, replace, or add new pages anytime. Every medicine added for that parent links to their prescription automatically.

- **Data Download, PDF Reports & Automatic PDF Import**  
  Export and **Download** Mom & Dad's complete offline `.json` backup (medicines, checkups, and prescription images/PDFs), or generate and **Download / Share a PDF Health Report** via WhatsApp, Email, or Drive. Uploading a Tablet Alert PDF report (or `.json` backup) via **+ Add Medicine / Checkup → Import PDF / Backup Data**, **Insert PDF**, or **Restore Backup (JSON / PDF)** automatically imports all tablets (with **Morning / Evening / Night** counts) and **doctor checkups**—including older Tablet Alert PDFs without embedded metadata.

- **Doctor Checkup Reminders**  
  Save upcoming hospital or doctor visits and receive automatic notifications **3 days before**, **1 day before**, and **on the appointment day**.

- **Instant Test Notification**  
  Tap **Test Notification** anytime on the Home, Reminders, or Profile tab to confirm alerts and sound are working properly on your device.

- **100% Offline & Private**  
  No Firebase, no server, no internet needed. All records are stored locally using **Hive**, and prescription photos are safely copied into app storage so OS cache cleanup never deletes them.

---

## Everyday Guide

### 1. Upload Mom or Dad's Prescription (Images or PDF)
1. Open the **Home** tab and select **Mom** or **Dad**.
2. In the **Prescription** card, tap **Gallery** (pick 1 or more photos at once), **Camera**, or **Insert PDF**.
3. Need to add Page 2 later? Tap **Add Page / PDF**. Tap any page thumbnail to **Swipe**, **Zoom**, **Rotate**, **Share**, **Replace**, or **Delete**.

### 2. Add a Monthly Tablet
1. Tap **Add Medicine / Checkup** → **Add Medicine**.
2. Choose **Mom** or **Dad**, enter the tablet name and dosage, and check **Morning**, **Afternoon / Evening**, and/or **Night**.
3. Under **Tablet Supply / Purchase Duration**, tap **1 Month** (or pick your own Start and End dates).
4. Tap **Save Medicine**. Both daily dose reminders and the final 6-day refill countdown alerts are scheduled automatically.

### 3. Add a Doctor Checkup
1. Tap **Add Medicine / Checkup** → **Add Doctor Checkup**.
2. Enter the checkup title, doctor/hospital name, date, and time.
3. Tap **Save Checkup** to schedule 3-day, 1-day, and appointment-day alerts.

### 4. Share, Download & Import Backup Data (.pdf / .json)
1. Tap **PDF / Backup Data** on the Home screen (or in **Profile**) to **Download** or **Share** a PDF Health Report or full offline `.json` backup.
2. To restore or copy data onto another device, tap **Add Medicine / Checkup → Import PDF / Backup Data** (or **Restore Backup (JSON / PDF)**, or **Insert PDF** on the Prescription card) and pick your Tablet Alert `.pdf` or `.json` file—your medicines, Morning/Evening/Night tablet counts, and checkups appear automatically.

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Framework** | Flutter & Dart |
| **Local Database** | Hive (`hive`, `hive_flutter`) |
| **Notifications** | `flutter_local_notifications`, `timezone`, `flutter_timezone` |
| **Images & Files** | `image_picker`, `file_picker`, `path_provider` |
| **PDF & Data Sharing** | `pdf`, `printing`, `share_plus`, `archive` |
| **Formatting & IDs** | `intl`, `uuid` |

---

## Project Structure

```text
lib/
  main.dart                       # App entry point, Hive & notification initialization
  models/
    medicine.dart                 # Medicine schedule & multi-slot model + Hive adapter
    medicine_history.dart         # History model + Hive adapter
    checkup.dart                  # Doctor appointment model + Hive adapter
  screens/
    home_screen.dart              # Dashboard, Medications, Checkups, Reminders, Profile & Import sheet
    add_medicine_screen.dart      # Add/edit medicine with Morning/Evening/Night & duration chips
    add_checkup_screen.dart       # Add/edit doctor checkup screen
    medicine_details_screen.dart  # Detailed tablet view & refill countdown banner
    prescription_view_screen.dart # Multi-page swipeable image & PDF prescription viewer
  services/
    database_service.dart         # Offline Hive CRUD & shared per-parent prescriptions
    data_transfer_service.dart    # JSON backup/restore, PDF health reports & legacy PDF table import
    notification_service.dart     # Deterministic 6-day end-date, dose & checkup scheduler
    image_service.dart            # Camera/gallery/PDF picker & cross-platform local/Web storage
  widgets/
    dashboard_card.dart           # Summary metric card
    medicine_card.dart            # Clean responsive medicine row card
    checkup_card.dart             # Appointment card
    rx_image.dart                 # Cross-platform prescription image widget (Android & Web)
  utils/
    constants.dart                # Purple & white Material 3 theme and constants
    date_utils.dart               # Schedule matching & countdown formatting helpers
```

---

## Build & Run Locally

### Prerequisites
- Flutter SDK (`3.41+`)
- Android SDK (API 24+ / target API 35) & Java 17+

### Install, Analyze & Test
```bash
flutter pub get
flutter analyze
flutter test
```

### Build Signed Android Release APK
```bash
flutter build apk --release
```
The output APK is saved at:
`build/app/outputs/flutter-apk/app-release.apk`

### Installing on Your Phone or Tablet
1. Copy `build/app/outputs/flutter-apk/app-release.apk` to your Android device.
2. Open it from your File Manager and allow **Install unknown apps** if prompted.
3. If Google Play Protect asks to confirm a sideloaded app, tap **More details → Install anyway**.
4. Open **Tablet Alert** and tap **Test Notification** to verify alerts are enabled.
