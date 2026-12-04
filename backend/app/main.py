import logging
import os
from typing import Any, Optional

import stripe
from dotenv import load_dotenv
from fastapi import FastAPI, Header, HTTPException, Request, status
from fastapi.concurrency import run_in_threadpool
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

load_dotenv()

logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO"))
logger = logging.getLogger("payment-demo")

DEMO_AMOUNT = 999
DEMO_CURRENCY = "usd"

app = FastAPI(
    title="Payment Lab Backend",
    version="1.0.0",
    description="Test-only Stripe PaymentIntent backend for the Payment Lab iOS demo.",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost", "http://127.0.0.1"],
    allow_credentials=False,
    allow_methods=["GET", "POST"],
    allow_headers=["Content-Type", "Stripe-Signature"],
)


class PaymentIntentResponse(BaseModel):
    paymentIntent: str
    publishableKey: str


def require_test_keys() -> tuple[str, str]:
    secret_key = os.getenv("STRIPE_SECRET_KEY", "")
    publishable_key = os.getenv("STRIPE_PUBLISHABLE_KEY", "")

    if not secret_key or not publishable_key:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Stripe test keys are missing. Set STRIPE_SECRET_KEY and STRIPE_PUBLISHABLE_KEY in backend/.env.",
        )

    if not secret_key.startswith("sk_test_") or not publishable_key.startswith("pk_test_"):
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="This demo accepts Stripe test keys only. Live keys are intentionally rejected.",
        )

    return secret_key, publishable_key


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok", "mode": "test"}


@app.post("/api/payment-intent", response_model=PaymentIntentResponse)
async def create_payment_intent() -> PaymentIntentResponse:
    secret_key, publishable_key = require_test_keys()
    stripe.api_key = secret_key

    try:
        payment_intent = await run_in_threadpool(
            stripe.PaymentIntent.create,
            amount=DEMO_AMOUNT,
            currency=DEMO_CURRENCY,
            automatic_payment_methods={"enabled": True, "allow_redirects": "never"},
            description="Payment Lab test purchase",
            metadata={"environment": "test", "source": "payment-lab-ios"},
        )
    except stripe.StripeError as exc:
        logger.warning("Stripe rejected PaymentIntent creation: %s", exc.user_message or type(exc).__name__)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=exc.user_message or "Stripe could not create the test PaymentIntent.",
        ) from exc

    if not payment_intent.client_secret:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Stripe created a PaymentIntent without a client secret.",
        )

    logger.info("Created Stripe test PaymentIntent %s", payment_intent.id)
    return PaymentIntentResponse(
        paymentIntent=payment_intent.client_secret,
        publishableKey=publishable_key,
    )


@app.post("/api/stripe/webhook")
async def stripe_webhook(
    request: Request,
    stripe_signature: Optional[str] = Header(default=None, alias="Stripe-Signature"),
) -> dict[str, bool]:
    webhook_secret = os.getenv("STRIPE_WEBHOOK_SECRET", "")
    if not webhook_secret:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="STRIPE_WEBHOOK_SECRET is not configured.",
        )
    if not stripe_signature:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Missing Stripe-Signature header.")

    payload = await request.body()
    try:
        event: Any = stripe.Webhook.construct_event(payload, stripe_signature, webhook_secret)
    except (ValueError, stripe.SignatureVerificationError) as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid webhook payload or signature.") from exc

    event_type = event["type"]
    event_id = event["id"]
    if event_type == "payment_intent.succeeded":
        logger.info("Webhook %s: test payment succeeded", event_id)
    elif event_type == "payment_intent.payment_failed":
        logger.info("Webhook %s: test payment failed", event_id)
    else:
        logger.info("Webhook %s: ignored event %s", event_id, event_type)

    return {"received": True}


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(
        app,
        host=os.getenv("HOST", "127.0.0.1"),
        port=int(os.getenv("PORT", "8000")),
    )

