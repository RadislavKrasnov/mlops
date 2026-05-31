import json
from datetime import datetime, timezone


def handler(event, context):
    print("Validating input data...")
    print("Received event:", json.dumps(event))

    dataset_path = event.get("dataset_path", "mock://iris.csv")

    return {
        "status": "valid",
        "step": "ValidateData",
        "dataset_path": dataset_path,
        "validated_at": datetime.now(timezone.utc).isoformat(),
        "source": event.get("source", "manual"),
        "commit": event.get("commit", "unknown"),
    }
