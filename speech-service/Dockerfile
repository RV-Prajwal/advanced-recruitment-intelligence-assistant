# Speech Service Dockerfile
FROM python:3.11-slim

WORKDIR /app

# Install system dependencies for speech processing
RUN apt-get update && apt-get install -y \
    gcc \
    g++ \
    curl \
    wget \
    unzip \
    libasound2-dev \
    portaudio19-dev \
    libportaudio2 \
    ffmpeg \
    && rm -rf /var/lib/apt/lists/*

# Copy requirements and install Python dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Download Vosk model (if not present)
RUN mkdir -p models/vosk && \
    cd models/vosk && \
    wget -q https://alphacephei.com/vosk/models/vosk-model-en-us-0.22.zip && \
    unzip -q vosk-model-en-us-0.22.zip && \
    rm vosk-model-en-us-0.22.zip

# Copy source code
COPY . .

# Create non-root user
RUN addgroup --system appgroup && adduser --system --group appuser
RUN chown -R appuser:appgroup /app
USER appuser

# Expose port
EXPOSE 8002

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=30s --retries=3 \
    CMD curl -f http://localhost:8002/health || exit 1

# Run the application
CMD ["uvicorn", "main_opensource:app", "--host", "0.0.0.0", "--port", "8002"]
