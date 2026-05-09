"""
Usage:
    python3 inference.py path/to/image.jpg
"""

import json
import sys
from pathlib import Path

import torch
from PIL import Image
from torchvision import models, transforms


MODEL_PATH = Path(__file__).resolve().parent / "model.pt"


def load_imagenet_labels() -> list[str]:
    weights = models.MobileNet_V2_Weights.DEFAULT
    return weights.meta["categories"]


def build_preprocess():
    weights = models.MobileNet_V2_Weights.DEFAULT
    return weights.transforms()


def predict(image_path: Path, top_k: int = 3) -> list[dict]:
    if not MODEL_PATH.exists():
        raise FileNotFoundError(
            f"Model file not found: {MODEL_PATH}. "
            "Run `python3 export_model.py` first."
        )

    if not image_path.exists():
        raise FileNotFoundError(f"Image file not found: {image_path}")

    model = torch.jit.load(str(MODEL_PATH), map_location="cpu")
    model.eval()

    preprocess = build_preprocess()
    labels = load_imagenet_labels()

    image = Image.open(image_path).convert("RGB")
    input_tensor = preprocess(image).unsqueeze(0)

    with torch.no_grad():
        output = model(input_tensor)
        probabilities = torch.nn.functional.softmax(output[0], dim=0)
        top_probabilities, top_indices = torch.topk(probabilities, top_k)

    predictions = []
    for probability, class_id in zip(top_probabilities, top_indices):
        predictions.append(
            {
                "class_id": int(class_id),
                "label": labels[int(class_id)],
                "probability": round(float(probability), 6),
            }
        )

    return predictions


def main() -> None:
    if len(sys.argv) != 2:
        print("Usage: python3 inference.py path/to/image.jpg", file=sys.stderr)
        sys.exit(1)

    image_path = Path(sys.argv[1])
    try:
        predictions = predict(image_path, top_k=3)
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(1)

    print(json.dumps({"image": str(image_path), "top_3": predictions}, indent=2))


if __name__ == "__main__":
    main()
