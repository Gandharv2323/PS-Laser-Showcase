<div align="center">

<img src="docs/images/hero.webp" alt="PS LASER: the app that runs a laser-cutting shop. Orders, machine jobs, worker progress and GST bills, on Android and iOS, in English, Hindi and Marathi." width="100%">

<br><br>

[![Get it on Google Play](https://img.shields.io/badge/Google%20Play-Download-1f2430?style=for-the-badge&logo=googleplay&logoColor=white&labelColor=f2761b)](https://play.google.com/store/apps/details?id=com.pslaser.pslaser)
[![Download on the App Store](https://img.shields.io/badge/App%20Store-Download-1f2430?style=for-the-badge&logo=apple&logoColor=white&labelColor=2257d8)](https://apps.apple.com/in/app/ps-laser/id6822844916)
[![App website](https://img.shields.io/badge/Website-info.pslaser.online-1f2430?style=for-the-badge&logo=googlechrome&logoColor=white&labelColor=7a2fd0)](https://info.pslaser.online)

**Flutter · Dart · Firebase · Cloudflare Workers · TypeScript**

</div>

<br>

PS Laser is the production app of a laser-cutting and sheet-metal shop in Pune. The owner creates orders and assigns jobs. Workers see their own queue and log progress from the shop floor, and the owner sees it update live.

This page shows how the app works. **The full source is private** because the app runs a real business; two self-contained modules are published in [`samples/`](samples).

<img src="docs/images/screens.webp" alt="Five app screens: orders, order timeline, job allocation, calendar and reports" width="100%">

<p align="center"><sub>Client, worker and part names in these screens are placeholders.</sub></p>

## What it does

| | |
|---|---|
| **Orders** | Each order is split into parts, and each part follows its own route through laser cutting, punching and powder coating |
| **Job allocation** | A shared queue per machine, or jobs assigned directly to a worker, with an automatic split that favours whoever has the least work |
| **Worker app** | Machine jobs, quantity logging and stage progress in English, Hindi or Marathi |
| **Billing** | GST bills, quotations and customer statements as PDFs, shared over WhatsApp |
| **Alerts and reports** | Push notifications, hourly delivery reminders, a daily summary, and a monthly PDF and Excel report |
| **AI assistant** | Answers questions about current orders, only after the user agrees to its use |

## How it is built

<img src="docs/images/architecture.webp" alt="The Flutter app talks to Cloud Firestore, guarded by access rules, and to a Cloudflare Worker. The Worker also reads and writes Firestore and handles sign-in, push alerts, the AI assistant, order images, scheduled jobs and reports." width="100%">

- **The phone is never trusted.** PINs are checked on the server against scrypt hashes. Firestore rules look up the user's current role on every request, so removing someone's access takes effect at once.
- **No secret ships in the app.** The AI, storage and push credentials exist only on the server.
- **Money is calculated in whole paise.** Long bills never drift by a rounding error. See [`gst_math.dart`](samples/lib/gst_math.dart).
- **It keeps working on a weak connection.** Orders are cached on the device and sync when the network returns.

## Tests

| Suite | Tests passing |
|---|---|
| Flutter app | 502 |
| Cloudflare Worker | 300 |
| Firestore access rules, run against the emulator | 238 |

## Try the samples

| Module | What it shows |
|---|---|
| [`allocation_engine.dart`](samples/lib/allocation_engine.dart) | Splits a quantity across workers, least-loaded first, so the parts always add up to the total |
| [`gst_math.dart`](samples/lib/gst_math.dart) | CGST, SGST and IGST, round-off and state codes, with no floating-point drift |

```bash
cd samples
dart pub get
dart test
```

## Developer

**Gandharv Shinde** · [GitHub](https://github.com/Gandharv2323)

<sub>© PS Laser. All rights reserved. The code and images here are for viewing only; no licence to reuse them is granted.</sub>
