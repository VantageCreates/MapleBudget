# 🍁 Maple Budget

A simple, private budgeting app for iPhone, made for **newcomers to Canada**.

Track your income and spending in CAD, plan the one-time costs of settling in, save toward goals, and see amounts in your home currency, all on your device. No account, no bank login, no internet needed.

## 🌐 Use it now (free, any phone)

**👉 [vantagecreates.github.io/MapleBudget](https://vantagecreates.github.io/MapleBudget/)**

Open the link on your phone, then add it to your home screen so it opens like an app:

- **iPhone (Safari):** tap **Share** → **Add to Home Screen**
- **Android (Chrome):** tap **⋮** → **Add to Home screen** / **Install app**

It works offline after the first visit. Your data is saved only in your phone's browser. Use **Settings → Export backup** now and then, because clearing your browser data erases it.

The web version lives in [`docs/`](docs/) (plain HTML, CSS and JavaScript, no build step). The native iPhone version is the Xcode project below.

## Features

- **Overview**: income, spending and what's left this month, a spending chart, budget usage, and progress on settling in and on your goals.
- **Activity**: every income and expense, grouped by month, with search, edit and swipe-to-delete.
- **Budget**: monthly limits per category (rent, groceries, transit, phone, money sent home…), with bars that turn red when you go over.
- **Settle In**: a checklist of common first-months costs and tasks: SIN, bank account, phone plan, rent deposit, health card, tenant insurance, winter gear, building credit, and more. Costs are editable estimates.
- **Goals**: savings goals (emergency fund, TFSA, RRSP, car, trip home…) with a progress ring and a "save X per month" calculation.
- **Home currency**: optionally show every amount in your home currency too, using a rate you enter. You can also enter an expense in your home currency and the app converts it to CAD.

## Requirements

- Xcode 26 or later
- iOS 18 or later

## Run it

1. Clone the repo and open `MapleBudget.xcodeproj` in Xcode.
2. Choose an iPhone simulator at the top of the window and press **⌘R**.

### On your own iPhone

1. In Xcode, go to **Settings → Accounts** and sign in with your Apple ID (free is fine).
2. Select the **MapleBudget** target → **Signing & Capabilities** → choose your team. If needed, change the bundle identifier to something unique.
3. Connect your iPhone, turn on **Developer Mode** (Settings → Privacy & Security), select it as the run destination, and press **⌘R**.
4. The first time, trust the developer on the iPhone: **Settings → General → VPN & Device Management**.

## Project layout

```
MapleBudget/
├── MapleBudgetApp.swift      App entry point and tabs
├── Models/
│   ├── Models.swift          SwiftData models (entries, categories, goals, checklist)
│   ├── SeedData.swift        Starting categories and newcomer checklist
│   └── Helpers.swift         Shared views and formatting
└── Views/                    One file per screen
```

Built with SwiftUI, SwiftData and Swift Charts.

## Disclaimer

The tips and cost estimates in the app are general information, not financial advice. Costs vary by city and province.
