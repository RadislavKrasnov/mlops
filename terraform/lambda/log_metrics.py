import json
from datetime import datetime, timezone


def handler(event, context):
    print("Logging training metrics...")
    print("Received event:", json.dumps(event))

    mock_metrics = {
        "accuracy": 0.84,
        "loss": 0.35,
    }

    return {
        "status": "logged",
        "step": "LogMetrics",
        "metrics": mock_metrics,
        "logged_at": datetime.now(timezone.utc).isoformat(),
        "previous_step": event,
    }
