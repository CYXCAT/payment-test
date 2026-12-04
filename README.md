# Payment Lab

A test-only SwiftUI payment demo with two selectable native flows:

1. **Stripe PaymentSheet** — creates a fixed USD 9.99 PaymentIntent on a small FastAPI backend and accepts Stripe test cards.
2. **StoreKit 2** — purchases a matching USD 9.99 non-consumable from a local `Products.storekit` configuration.

No real charge is possible when the documented setup is used. The backend deliberately rejects Stripe live keys.

## Requirements

- macOS with Xcode 16 or later
- Python 3.9 or later
- A Stripe account in **test mode**
- Internet access the first time Xcode resolves the Stripe iOS package

## 1. Start the Stripe test backend

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
```

Open `.env` and replace the placeholders with test keys from the Stripe Dashboard. Never put `sk_test_...` in the iOS app or commit `.env`.

```bash
uvicorn app.main:app --reload --env-file .env
```

Or start it directly (this also loads `backend/.env`):

```bash
python app/main.py
```

Verify it at <http://127.0.0.1:8000/health>. The iOS Simulator uses that address by default.

For a physical iPhone, point `PAYMENT_BACKEND_URL` in `PaymentDemo/Info.plist` to an HTTPS development endpoint or to your Mac's reachable LAN address. Plain HTTP is intentionally allowed only for local networking.

## 2. Run the iOS app

Open `PaymentDemo.xcodeproj`, select the **PaymentDemo** scheme, choose an iPhone Simulator, and run.

The shared scheme already enables `PaymentDemo/Products.storekit`. Xcode therefore supplies the StoreKit product locally; App Store Connect and a Sandbox Apple Account are not required for this demo.

### Stripe test cards

- Success: `4242 4242 4242 4242`
- 3D Secure: `4000 0025 0000 3155`
- Decline: `4000 0000 0000 9995`

Use any future expiration date, any three-digit CVC, and any postal code. These are Stripe test numbers, not real cards.

## 3. Optional webhook testing

The webhook endpoint verifies Stripe signatures when `STRIPE_WEBHOOK_SECRET` is set.

```bash
stripe listen --forward-to localhost:8000/api/stripe/webhook
```

Copy the displayed `whsec_...` value into `backend/.env`, restart the backend, then trigger or complete a test payment. The backend logs only event and PaymentIntent IDs, never secrets or card details.

## Tests

Backend:

```bash
cd backend
source .venv/bin/activate
pytest
```

iOS:

```bash
xcodebuild test \
  -project PaymentDemo.xcodeproj \
  -scheme PaymentDemo \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

Use any installed iPhone Simulator name if that device is unavailable.

## Regenerating the Xcode project

The generated `.xcodeproj` is committed for convenience. If you edit `project.yml` and have XcodeGen installed:

```bash
xcodegen generate
```

## Important production note

This is an integration lab, not an App Store-ready checkout. Apple requires StoreKit for many digital goods and services consumed in an app; Stripe is generally appropriate for permitted physical goods, services, and other policy-compliant cases. Before shipping, review current App Store rules, use a production backend with authentication and idempotency, calculate prices server-side from trusted catalog data, fulfill only after server-side payment verification, and store webhook event IDs to make processing idempotent.

