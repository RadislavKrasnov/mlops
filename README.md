
## 1. Install development tools

The script is designed for Ubuntu/Debian-based systems.

```bash
chmod +x install_dev_tools.sh
./install_dev_tools.sh
```

It checks and installs:

- Docker;
- Docker Compose;
- Python 3.9+;
- pip;
- Django;
- torch;
- torchvision;
- pillow.

The script writes logs and version checks to:

```bash
install.log
```

## 2. Export TorchScript model

```bash
python3 export_model.py
```

This creates:

```bash
model.pt
```

The model is based on `torchvision.models.mobilenet_v2`.

## 3. Run inference locally

Use any `.jpg` or `.png` image.

```bash
python3 inference.py example.jpg
```

Expected output format:

```json
{
  "image": "example.jpg",
  "top_3": [
    {
      "class_id": 208,
      "label": "Labrador retriever",
      "probability": 0.652321
    }
  ]
}
```

## 4. Build Docker images

Fat image:

```bash
docker build -f Dockerfile.fat -t ml-infer-fat .
```

Slim image:

```bash
docker build -f Dockerfile.slim -t ml-infer-slim .
```

## 5. Run Docker inference

From the `root` directory:

```bash
docker run --rm -v "$PWD:/data" ml-infer-fat /data/example.jpg
```

```bash
docker run --rm -v "$PWD:/data" ml-infer-slim /data/example.jpg
```

## 6. Compare images

Check sizes:

```bash
docker images | grep ml-infer
```

Check layer history:

```bash
docker history ml-infer-fat
docker history ml-infer-slim
```

Layer count:

```bash
docker history ml-infer-fat -q | wc -l
docker history ml-infer-slim -q | wc -l
```
