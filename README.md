# AdShield (ClearNet)

Privacy-focused, non-root Android ad and tracker protection platform built with **Flutter**, **Kotlin (`VpnService`)**, **Node.js**, and **PostgreSQL**.

## Project Structure
- `lib/` — Flutter UI (`screens/`, `widgets/`), state/business logic (`state/`), and services (`services/`).
- `android/app/src/main/kotlin/com/clearnet/adshield/` — Modular native Android VPN & DNS filtering engine.
- `backend/` — Node.js REST API, PostgreSQL database layer, Google Play Billing verification, and usage accounting.
- `test/` — Dedicated `unit/`, `widget/`, and `integration/` tests.
- `docs/` — Technical architecture and compatibility documentation (`docs/ARCHITECTURE.md`).

## Current Status
**Phase 1: Project Foundation** — Flutter project initialized with `com.clearnet.adshield`, Material 3 light/dark theme, 9-screen navigation, and initial Dashboard UI.
