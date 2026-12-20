<div align="center">

<img src="docs/images/hero.webp" alt="PS LASER: the app that runs a laser-cutting shop. Orders, machine jobs, worker progress and GST bills, on Android and iOS, in English, Hindi and Marathi." width="100%">

<br><br>

<p align="center">
<a href="https://play.google.com/store/apps/details?id=com.pslaser.pslaser"><img height="60" align="middle" alt="Get it on Google Play" src="https://play.google.com/intl/en_us/badges/static/images/badges/en_badge_web_generic.png"></a>
&nbsp;&nbsp;
<a href="https://apps.apple.com/in/app/ps-laser/id6822844916"><img height="46" align="middle" alt="Download on the App Store" src="https://tools.applemediaservices.com/api/badges/download-on-the-app-store/black/en-us?size=250x83"></a>
&nbsp;&nbsp;
<a href="https://info.pslaser.online"><img height="46" align="middle" alt="App website: info.pslaser.online" src="https://img.shields.io/badge/Website-info.pslaser.online-1f2430?style=for-the-badge&logo=googlechrome&logoColor=white&labelColor=7a2fd0"></a>
</p>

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
| Flutter app | 517 |
| Cloudflare Worker | 359 |
| Firestore access rules, run against the emulator | 263 |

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
