FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    MODEL_PATH=/models/model.pkl \
    REFERENCE_STATS_PATH=/models/reference_stats.json \
    REFERENCE_DATA_PATH=/models/reference_data.npy \
    DRIFT_DETECTOR_PATH=/models/drift_detector

WORKDIR /app

COPY app/requirements.txt /app/requirements.txt
RUN pip install --no-cache-dir -r /app/requirements.txt

COPY app/main.py /app/main.py
COPY model/model.pkl /models/model.pkl
COPY model/reference_stats.json /models/reference_stats.json
COPY model/reference_data.npy /models/reference_data.npy
COPY model/drift_detector /models/drift_detector

EXPOSE 8080
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8080"]
