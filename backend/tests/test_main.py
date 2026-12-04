from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health_reports_test_mode() -> None:
    response = client.get("/health")

    assert response.status_code == 200
    assert response.json() == {"status": "ok", "mode": "test"}


def test_payment_intent_requires_keys(monkeypatch) -> None:
    monkeypatch.delenv("STRIPE_SECRET_KEY", raising=False)
    monkeypatch.delenv("STRIPE_PUBLISHABLE_KEY", raising=False)

    response = client.post("/api/payment-intent")

    assert response.status_code == 503
    assert "test keys are missing" in response.json()["detail"]


def test_live_keys_are_rejected(monkeypatch) -> None:
    monkeypatch.setenv("STRIPE_SECRET_KEY", "sk_live_not_allowed")
    monkeypatch.setenv("STRIPE_PUBLISHABLE_KEY", "pk_live_not_allowed")

    response = client.post("/api/payment-intent")

    assert response.status_code == 503
    assert "Live keys" in response.json()["detail"]

