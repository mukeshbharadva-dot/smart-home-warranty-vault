# Smart Home & Warranty Vault Pro

An advanced, **100% offline-first** Flutter mobile application (Android & iOS) built with **Material 3** (calm teal & slate palette, Light & Dark mode) to manage household appliance bills, standard & extended warranties (AMC), serial/IMEI numbers, service histories, and maintenance reminders.

## Key Features

- **App Lock & Vault Dashboard (Tab 1)**:
  - Optional Fingerprint / Face ID / Device PIN startup lock (`local_auth`).
  - Live KPI cards: **Total Protected Asset Value (₹)**, **Expiring Soon**, and **Active / AMC**.
  - Instant search + dual filter chips (**Category** & **Room/Owner tag**).
  - Item cards with brand badge, room tag, bill thumbnail, and color-coded status pills (**Green** = Active, **Blue** = Under AMC, **Amber** = Expiring Soon, **Red** = Expired).
- **Smart Add / Edit Appliance with Offline OCR**:
  - **Scan Bill to Auto-Fill** via on-device **Google ML Kit Text Recognition** (`google_mlkit_text_recognition`) to extract Purchase Date, Total Amount, and Serial/IMEI from receipt photos.
  - Core product details, Standard Bill & Warranty Card attachments, toggleable **Extended Warranty / AMC section**, and toggleable **Periodic Service Reminder** (3, 6, or 12 months).
- **Item Details & 1-Tap Claim Kit**:
  - Full-screen **Zoomable Multi-Page Document Viewer** for images and multi-page PDFs (Standard Bill, Warranty Card, Extended AMC).
  - One-tap **Copy Serial/IMEI**, **Call Customer Care**, and **Generate & Share 1-Tap Claim Kit PDF** (combines specs, serial/IMEI, coverage, bills, and service history for WhatsApp/email).
  - Interactive **Service & Repair History timeline**.
- **Reminders & Maintenance Calendar (Tab 2)**:
  - Urgency-grouped upcoming expirations & maintenance tasks (Overdue, Next 7 Days, Next 30 Days, Later).
  - **Mark Service Done** action that logs service history and auto-schedules the next reminder cycle.
- **Insights, Backup & Settings (Tab 3)**:
  - Category-wise appliance spending donut chart & breakdown bars (`fl_chart`).
  - **Full Vault Backup & Restore**: Export/Import standard `.zip` or passphrase-protected **AES-256-CBC + HMAC-SHA256 `.vault`** archives (SQLite DB + all offline bill/AMC files).
  - Security lock toggle, Theme selector (System/Light/Dark), alert lead-time, and currency setting (default `₹ INR`).
- **3 Pre-Loaded Sample Appliances**: LG 8kg Front Load Washing Machine (with Onsitego AMC & service log), Samsung Galaxy S24 Ultra (expiring soon), and Daikin 1.5 Ton Split AC (periodic service due soon), complete with generated offline bill & PDF documents.

## Modular Architecture

```text
lib/
├── main.dart
├── models/        # Appliance, ExtendedWarranty, ServiceLog, AppSettings, ReminderItem, OcrExtractionResult
├── providers/     # VaultProvider (ChangeNotifier state controller)
├── screens/       # AppLock, MainShell, VaultHome, AddEditAppliance, ApplianceDetail, DocumentViewer, Reminders, InsightsSettings
├── services/      # DatabaseService, FileStorageService, OcrService, AuthService, NotificationService, ClaimKitPdfService, BackupService, PermissionService
├── theme/         # Material 3 calm Teal & Slate Light/Dark themes + WarrantyStatusColors
├── utils/         # Formatters (Indian ₹ grouping, calendar month arithmetic, phone sanitizer)
└── widgets/       # ApplianceCard, StatusPill, SummaryMetricCard, SpendingChartCard, ServiceLogTimeline, DocumentAttachmentTile
```

## Building the Installable Android APK & iOS App

### Android APK (installs on Android devices)
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
The installable APK is generated at:
`build/app/outputs/flutter-apk/app-release.apk`

### iOS Build (requires macOS + Xcode)
An `.apk` file installs only on Android. To install on iOS devices, open the same Flutter project on macOS with Xcode:
```bash
flutter pub get
cd ios && pod install && cd ..
flutter build ipa --release
```
Or push this repository to GitHub to run the included [`.github/workflows/build_mobile.yml`](.github/workflows/build_mobile.yml) workflow automatically.
