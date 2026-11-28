# Gymgo-partner

Gym Partner App for user app GymGo

A Flutter mobile application built for gym owners/partners, sharing a Firebase backend with the member app.

## Key Features
- **Partner Authentication:** Sign up and sign in using Firebase Authentication.
- **Gym Registration & Status Control:** Register gym details (`gymName`, `address`, `city`, `perVisitFee`, `commissionPercent`) and toggle active/inactive status in real time.
- **QR Code Check-In Scanner:** Scan member QR codes using `mobile_scanner` and process check-ins atomically via Firestore transactions.
- **Duplicate Check-In Prevention & Settlement Calculation:** Blocks repeated check-ins within a configurable time window, calculates platform commission and gym earnings, and updates `pendingSettlement`.
- **Live Partner Dashboard:** View gym status, pending settlement amount, and real-time check-in history.

## Tech Stack
- **Framework:** Flutter (Dart)
- **Backend & Database:** Firebase Core, Firebase Authentication, Cloud Firestore
- **Scanner:** `mobile_scanner`
