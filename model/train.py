import json
from pathlib import Path

import joblib
import numpy as np
from alibi_detect.cd import KSDrift
from alibi_detect.saving import save_detector
from sklearn.datasets import load_iris
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import accuracy_score
from sklearn.model_selection import train_test_split

ROOT = Path(__file__).resolve().parents[1]
MODEL_DIR = ROOT / "model"
MODEL_PATH = MODEL_DIR / "model.pkl"
REFERENCE_STATS_PATH = MODEL_DIR / "reference_stats.json"
REFERENCE_DATA_PATH = MODEL_DIR / "reference_data.npy"
DRIFT_DETECTOR_DIR = MODEL_DIR / "drift_detector"
SUMMARY_PATH = MODEL_DIR / "training_summary.json"


def main() -> None:
    MODEL_DIR.mkdir(parents=True, exist_ok=True)
    DRIFT_DETECTOR_DIR.mkdir(parents=True, exist_ok=True)

    iris = load_iris()
    X, y = iris.data, iris.target
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.25, random_state=42, stratify=y
    )

    model = RandomForestClassifier(n_estimators=150, max_depth=5, random_state=42)
    model.fit(X_train, y_train)

    predictions = model.predict(X_test)
    accuracy = accuracy_score(y_test, predictions)

    joblib.dump(model, MODEL_PATH)

    # Reference data is used by Alibi Detect KSDrift during inference.
    np.save(REFERENCE_DATA_PATH, X_train.astype(np.float32))

    drift_detector = KSDrift(x_ref=X_train.astype(np.float32), p_val=0.05)
    save_detector(drift_detector, str(DRIFT_DETECTOR_DIR))

    stats = {
        "dataset": "sklearn_iris",
        "feature_names": iris.feature_names,
        "mean": np.mean(X_train, axis=0).tolist(),
        "std": np.std(X_train, axis=0).tolist(),
        "n_reference_rows": int(X_train.shape[0]),
        "drift_detector": {
            "library": "alibi-detect",
            "method": "KSDrift",
            "p_val": 0.05,
            "artifact_path": str(DRIFT_DETECTOR_DIR),
            "reference_data_path": str(REFERENCE_DATA_PATH),
        },
    }
    REFERENCE_STATS_PATH.write_text(json.dumps(stats, indent=2), encoding="utf-8")

    summary = {
        "model_type": "RandomForestClassifier",
        "accuracy": accuracy,
        "model_path": str(MODEL_PATH),
        "reference_stats_path": str(REFERENCE_STATS_PATH),
        "reference_data_path": str(REFERENCE_DATA_PATH),
        "drift_detector_path": str(DRIFT_DETECTOR_DIR),
        "drift_detector_library": "alibi-detect",
        "drift_detector_method": "KSDrift",
    }
    SUMMARY_PATH.write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
