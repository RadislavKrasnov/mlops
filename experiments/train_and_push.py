from __future__ import annotations

import os
import shutil
import tempfile
from dataclasses import dataclass
from pathlib import Path

import joblib
import mlflow
import mlflow.sklearn
from dotenv import load_dotenv
from prometheus_client import CollectorRegistry, Gauge, push_to_gateway
from sklearn.datasets import load_iris
from sklearn.linear_model import SGDClassifier
from sklearn.metrics import accuracy_score, log_loss
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler
from sklearn.pipeline import Pipeline

load_dotenv()

ROOT_DIR = Path(__file__).resolve().parents[1]
BEST_MODEL_DIR = ROOT_DIR / "best_model"
EXPERIMENT_NAME = os.getenv("MLFLOW_EXPERIMENT_NAME", "Iris Classification PushGateway")
PUSHGATEWAY_URL = os.getenv("PUSHGATEWAY_URL", "localhost:9091")


@dataclass(frozen=True)
class TrainConfig:
    learning_rate: float
    epochs: int
    alpha: float


@dataclass
class RunResult:
    run_id: str
    accuracy: float
    loss: float
    model_uri: str
    config: TrainConfig


CONFIGS: list[TrainConfig] = [
    TrainConfig(learning_rate=0.001, epochs=1000, alpha=0.0001),
    TrainConfig(learning_rate=0.005, epochs=1500, alpha=0.0001),
    TrainConfig(learning_rate=0.010, epochs=2000, alpha=0.0001),
    TrainConfig(learning_rate=0.020, epochs=2500, alpha=0.0005),
]


def require_env(name: str) -> str:
    value = os.getenv(name)
    if not value:
        raise RuntimeError(f"Missing required environment variable: {name}")
    return value


def configure_mlflow() -> str:
    tracking_uri = require_env("MLFLOW_TRACKING_URI")
    mlflow.set_tracking_uri(tracking_uri)
    mlflow.set_experiment(EXPERIMENT_NAME)
    return tracking_uri


def push_metrics_to_gateway(run_id: str, accuracy: float, loss: float, config: TrainConfig) -> None:
    """Push one run's metrics to PushGateway with run_id labels."""
    registry = CollectorRegistry()

    accuracy_gauge = Gauge(
        "mlflow_accuracy",
        "Accuracy of a tracked MLflow experiment run",
        ["run_id", "learning_rate", "epochs", "alpha"],
        registry=registry,
    )
    loss_gauge = Gauge(
        "mlflow_loss",
        "Log loss of a tracked MLflow experiment run",
        ["run_id", "learning_rate", "epochs", "alpha"],
        registry=registry,
    )

    labels = {
        "run_id": run_id,
        "learning_rate": str(config.learning_rate),
        "epochs": str(config.epochs),
        "alpha": str(config.alpha),
    }

    accuracy_gauge.labels(**labels).set(accuracy)
    loss_gauge.labels(**labels).set(loss)

    push_to_gateway(
        PUSHGATEWAY_URL,
        job="mlflow_experiment",
        registry=registry,
        grouping_key={"run_id": run_id},
    )


def build_model(config: TrainConfig) -> Pipeline:
    return Pipeline(
        steps=[
            ("scaler", StandardScaler()),
            (
                "classifier",
                SGDClassifier(
                    loss="log_loss",
                    learning_rate="constant",
                    eta0=config.learning_rate,
                    max_iter=config.epochs,
                    alpha=config.alpha,
                    random_state=42,
                    tol=1e-4,
                ),
            ),
        ]
    )


def train_one_run(config: TrainConfig, x_train, x_test, y_train, y_test) -> RunResult:
    with mlflow.start_run(run_name=f"lr={config.learning_rate}-epochs={config.epochs}") as run:
        run_id = run.info.run_id

        mlflow.log_param("learning_rate", config.learning_rate)
        mlflow.log_param("epochs", config.epochs)
        mlflow.log_param("alpha", config.alpha)
        mlflow.log_param("model_type", "SGDClassifier(log_loss)")

        model = build_model(config)
        model.fit(x_train, y_train)

        y_pred = model.predict(x_test)
        y_proba = model.predict_proba(x_test)

        accuracy = float(accuracy_score(y_test, y_pred))
        loss = float(log_loss(y_test, y_proba))

        mlflow.log_metric("accuracy", accuracy)
        mlflow.log_metric("loss", loss)

        mlflow.sklearn.log_model(model, artifact_path="model")
        model_uri = f"runs:/{run_id}/model"

        with tempfile.TemporaryDirectory() as tmpdir:
            local_model_file = Path(tmpdir) / "model.joblib"
            joblib.dump(model, local_model_file)
            mlflow.log_artifact(str(local_model_file), artifact_path="joblib_model")

        push_metrics_to_gateway(run_id, accuracy, loss, config)

        print(
            f"run_id={run_id} | lr={config.learning_rate} | epochs={config.epochs} | "
            f"alpha={config.alpha} | accuracy={accuracy:.4f} | loss={loss:.4f}"
        )

        return RunResult(
            run_id=run_id,
            accuracy=accuracy,
            loss=loss,
            model_uri=model_uri,
            config=config,
        )


def save_best_model(best_run: RunResult) -> None:
    BEST_MODEL_DIR.mkdir(parents=True, exist_ok=True)

    for item in BEST_MODEL_DIR.iterdir():
        if item.is_dir():
            shutil.rmtree(item)
        else:
            item.unlink()

    downloaded_path = mlflow.artifacts.download_artifacts(artifact_uri=best_run.model_uri)
    source = Path(downloaded_path)

    target = BEST_MODEL_DIR / "model"
    if source.is_dir():
        shutil.copytree(source, target)
    else:
        shutil.copy2(source, target)

    summary = BEST_MODEL_DIR / "best_run_summary.txt"
    summary.write_text(
        "Best MLflow run\n"
        f"run_id={best_run.run_id}\n"
        f"accuracy={best_run.accuracy}\n"
        f"loss={best_run.loss}\n"
        f"learning_rate={best_run.config.learning_rate}\n"
        f"epochs={best_run.config.epochs}\n"
        f"alpha={best_run.config.alpha}\n"
        f"model_uri={best_run.model_uri}\n",
        encoding="utf-8",
    )


def main() -> None:
    tracking_uri = configure_mlflow()
    print(f"MLflow tracking URI: {tracking_uri}")
    print(f"PushGateway URL: {PUSHGATEWAY_URL}")

    iris = load_iris()
    x_train, x_test, y_train, y_test = train_test_split(
        iris.data,
        iris.target,
        test_size=0.25,
        random_state=42,
        stratify=iris.target,
    )

    results = [train_one_run(config, x_train, x_test, y_train, y_test) for config in CONFIGS]

    best_run = max(results, key=lambda item: item.accuracy)
    save_best_model(best_run)

    print("\nBest model selected:")
    print(f"  run_id:   {best_run.run_id}")
    print(f"  accuracy: {best_run.accuracy:.4f}")
    print(f"  loss:     {best_run.loss:.4f}")
    print(f"  saved to: {BEST_MODEL_DIR}")


if __name__ == "__main__":
    main()
