from pathlib import Path
import torch
from torchvision import models

MODEL_PATH = Path("model.pt")

def main() -> None:
    print("Loading pretrained MobileNetV2 model...")

    weights = models.MobileNet_V2_Weights.DEFAULT
    model = models.mobilenet_v2(weights=weights)
    model.eval()

    # [batch, channels, height, width]
    dummy_input = torch.rand(1, 3, 224, 224)

    print("Tracing model with torch.jit.trace...")
    traced_model = torch.jit.trace(model, dummy_input)

    traced_model.save(str(MODEL_PATH))
    print(f"Model exported successfully to {MODEL_PATH.resolve()}")


if __name__ == "__main__":
    main()
