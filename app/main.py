import json
import logging
import os
import time
from pathlib import Path
from typing import Any, Dict, List, Optional

import joblib
import numpy as np
import requests
from fastapi import FastAPI, Request, Response
from pydantic import BaseModel, Field
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO"), format="%(asctime)s %(levelname)s %(message)s")
logger = logging.getLogger("aiops-quality-api")

MODEL_PATH = Path(os.getenv("MODEL_PATH", "/models/model.pkl"))
REFERENCE_STATS_PATH = Path(os.getenv("REFERENCE_STATS_PATH", "/models/reference_stats.json"))
REFERENCE_DATA_PATH = Path(os.getenv("REFERENCE_DATA_PATH", "/models/reference_data.npy"))
DRIFT_DETECTOR_PATH = Path(os.getenv("DRIFT_DETECTOR_PATH", "/models/drift_detector"))
DRIFT_ENABLED = os.getenv("DRIFT_ENABLED", "true").lower() == "true"
DRIFT_P_VALUE = float(os.getenv("DRIFT_P_VALUE", "0.05"))
GITLAB_RETRAIN_WEBHOOK_URL = os.getenv("GITLAB_RETRAIN_WEBHOOK_URL", "")
GITLAB_TRIGGER_TOKEN = os.getenv("GITLAB_TRIGGER_TOKEN", "")

REQUEST_COUNT = Counter("inference_requests_total", "Total inference requests", ["endpoint", "status"])
DRIFT_COUNT = Counter("drift_detected_total", "Total drift detections", ["reason"])
PREDICTION_COUNT = Counter("model_predictions_total", "Total predictions returned by the model")
REQUEST_LATENCY = Histogram("inference_latency_seconds", "Inference request latency", ["endpoint"])


class PredictRequest(BaseModel):
    features: Optional[List[float]] = Field(default=None, description="Single feature vector")
    instances: Optional[List[List[float]]] = Field(default=None, description="Batch of feature vectors")


class PredictionResponse(BaseModel):
    predictions: List[Any]
    drift_detected: bool
    drift_reason: Optional[str] = None
    model_path: str


class AlibiKSDriftDetector:
    """Alibi Detect based tabular drift detector.
    """

    def __init__(self, detector_path: Path, reference_data_path: Path, p_val: float = 0.05):
        self.detector_path = detector_path
        self.reference_data_path = reference_data_path
        self.p_val = p_val
        self.detector = self._load_or_create_detector()

    def _load_or_create_detector(self) -> Any:
        try:
            from alibi_detect.cd import KSDrift
            from alibi_detect.saving import load_detector
        except ImportError as exc:
            logger.error("Alibi Detect is not installed. Install app/requirements.txt. Error: %s", exc)
            raise

        if self.detector_path.exists() and any(self.detector_path.iterdir()):
            logger.info("Loading Alibi Detect drift detector from %s", self.detector_path)
            return load_detector(str(self.detector_path))

        if not self.reference_data_path.exists():
            raise FileNotFoundError(
                f"Reference data file not found at {self.reference_data_path}. "
                "Run model/train.py to generate reference_data.npy or mount a saved Alibi detector."
            )

        logger.info("Creating Alibi Detect KSDrift detector from %s", self.reference_data_path)
        reference_data = np.load(self.reference_data_path)
        return KSDrift(x_ref=reference_data, p_val=self.p_val)

    def check(self, rows: np.ndarray) -> Dict[str, Any]:
        result = self.detector.predict(rows, return_p_val=True, return_distance=True)
        data = result.get("data", {})
        is_drift = bool(data.get("is_drift", 0))
        if not is_drift:
            return {"drift_detected": False, "reason": None}

        p_values = data.get("p_val", [])
        distances = data.get("distance", [])
        p_values_list = np.array(p_values).astype(float).tolist()
        distances_list = np.array(distances).astype(float).tolist()
        min_p_value = float(np.min(p_values_list)) if p_values_list else None
        max_distance = float(np.max(distances_list)) if distances_list else None
        reason = (
            f"alibi_ksdrift p_val_threshold={self.p_val} "
            f"min_p_value={min_p_value} max_distance={max_distance}"
        )
        return {
            "drift_detected": True,
            "reason": reason,
            "raw_result": data,
        }

app = FastAPI(title="AIOps Quality Project Inference API", version="1.0.0")
model = None
drift_detector: Optional[AlibiKSDriftDetector] = None


def load_model() -> Any:
    if not MODEL_PATH.exists():
        raise FileNotFoundError(f"Model file not found at {MODEL_PATH}. Run model/train.py first or mount model artifact.")
    logger.info("Loading model from %s", MODEL_PATH)
    return joblib.load(MODEL_PATH)


def normalize_input(payload: PredictRequest) -> np.ndarray:
    if payload.instances is not None:
        rows = payload.instances
    elif payload.features is not None:
        rows = [payload.features]
    else:
        raise ValueError("Request must contain either 'features' or 'instances'.")

    arr = np.array(rows, dtype=float)
    if arr.ndim != 2:
        raise ValueError("Input must be a 2D array or one feature vector.")
    return arr


def predict(data: np.ndarray) -> List[Any]:
    predictions = model.predict(data)
    return predictions.tolist()


def trigger_retrain_pipeline(reason: str) -> None:
    if not GITLAB_RETRAIN_WEBHOOK_URL:
        logger.info("Retrain webhook is not configured. Drift event logged only.")
        return

    payload = {"token": GITLAB_TRIGGER_TOKEN, "ref": os.getenv("GITLAB_REF", "final-project"), "variables[DRIFT_REASON]": reason}
    try:
        response = requests.post(GITLAB_RETRAIN_WEBHOOK_URL, data=payload, timeout=5)
        logger.info("Retrain webhook status=%s body=%s", response.status_code, response.text[:300])
    except Exception as exc:
        logger.exception("Failed to trigger retrain webhook: %s", exc)


@app.on_event("startup")
def startup() -> None:
    global model, drift_detector
    model = load_model()
    if DRIFT_ENABLED:
        drift_detector = AlibiKSDriftDetector(DRIFT_DETECTOR_PATH, REFERENCE_DATA_PATH, DRIFT_P_VALUE)
    logger.info("Inference API started. Drift enabled=%s", DRIFT_ENABLED)


@app.middleware("http")
async def metrics_middleware(request: Request, call_next):
    start = time.perf_counter()
    status = "500"
    try:
        response = await call_next(request)
        status = str(response.status_code)
        return response
    finally:
        REQUEST_LATENCY.labels(endpoint=request.url.path).observe(time.perf_counter() - start)
        REQUEST_COUNT.labels(endpoint=request.url.path, status=status).inc()


@app.get("/health")
def health() -> Dict[str, Any]:
    return {"status": "ok", "model_loaded": model is not None, "drift_enabled": DRIFT_ENABLED}


@app.post("/predict", response_model=PredictionResponse)
def predict_endpoint(payload: PredictRequest) -> PredictionResponse:
    rows = normalize_input(payload)

    logger.info("inference_input=%s", json.dumps(rows.tolist()))
    predictions = predict(rows)
    PREDICTION_COUNT.inc(len(predictions))

    drift_detected = False
    drift_reason = None
    if drift_detector is not None:
        drift_result = drift_detector.check(rows)
        drift_detected = drift_result["drift_detected"]
        drift_reason = drift_result["reason"]
        if drift_detected:
            DRIFT_COUNT.labels(reason="alibi_ksdrift").inc()
            logger.warning("Drift detected: %s input=%s", drift_reason, rows.tolist())
            trigger_retrain_pipeline(drift_reason or "drift_detected")

    logger.info("inference_output=%s drift_detected=%s", json.dumps(predictions), drift_detected)
    return PredictionResponse(
        predictions=predictions,
        drift_detected=drift_detected,
        drift_reason=drift_reason,
        model_path=str(MODEL_PATH),
    )


@app.get("/metrics")
def metrics() -> Response:
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)
