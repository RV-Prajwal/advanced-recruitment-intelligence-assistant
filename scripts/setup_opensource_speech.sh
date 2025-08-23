#!/bin/bash

# ARIA Open-Source Speech Services Setup Script
# This script installs and configures Mozilla TTS and Vosk/DeepSpeech services
# to replace Google Cloud TTS/STT APIs

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
ARIA_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODELS_DIR="${ARIA_ROOT}/models"
SPEECH_SERVICE_DIR="${ARIA_ROOT}/backend/speech-service"
TTS_SERVICE_DIR="${ARIA_ROOT}/backend/ai-services/voice-synthesis-service"

# Model URLs and configurations
VOSK_MODEL_URL="https://alphacephei.com/vosk/models/vosk-model-en-us-0.22.zip"
VOSK_MODEL_SIZE="1.8GB"
DEEPSPEECH_MODEL_URL="https://github.com/mozilla/DeepSpeech/releases/download/v0.9.3/deepspeech-0.9.3-models.pbmm"
DEEPSPEECH_SCORER_URL="https://github.com/mozilla/DeepSpeech/releases/download/v0.9.3/deepspeech-0.9.3-models.scorer"

# Mozilla TTS models (Tacotron2 + HiFi-GAN)
MOZILLA_TTS_TACOTRON2_URL="https://github.com/coqui-ai/TTS/releases/download/v0.0.10/tts_model_en_ljspeech_tacotron2-DCA.zip"
MOZILLA_TTS_HIFIGAN_URL="https://github.com/coqui-ai/TTS/releases/download/v0.0.10/vocoder_model_en_ljspeech_hifigan_v2.zip"

print_header() {
    echo -e "${BLUE}"
    echo "=================================="
    echo "$1"
    echo "=================================="
    echo -e "${NC}"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

check_command() {
    if ! command -v $1 &> /dev/null; then
        print_error "$1 is required but not installed."
        return 1
    fi
}

check_python_version() {
    python_version=$(python3 -c 'import sys; print(".".join(map(str, sys.version_info[:2])))')
    required_version="3.8"
    
    if python3 -c "import sys; exit(0 if sys.version_info >= (3, 8) else 1)"; then
        print_success "Python version $python_version is compatible"
        return 0
    else
        print_error "Python $required_version or higher is required. Found: $python_version"
        return 1
    fi
}

download_with_progress() {
    local url=$1
    local output=$2
    local size=$3
    
    print_info "Downloading: $(basename $output) ${size:+($size)}"
    
    if command -v wget &> /dev/null; then
        wget --progress=bar:force:noscroll -O "$output" "$url"
    elif command -v curl &> /dev/null; then
        curl -L --progress-bar -o "$output" "$url"
    else
        print_error "Neither wget nor curl is available for downloading"
        return 1
    fi
}

extract_archive() {
    local archive=$1
    local destination=$2
    local archive_type="${archive##*.}"
    
    print_info "Extracting $(basename $archive)..."
    
    case $archive_type in
        "zip")
            if command -v unzip &> /dev/null; then
                unzip -q "$archive" -d "$destination"
            else
                print_error "unzip is required to extract ZIP files"
                return 1
            fi
            ;;
        "tar.gz"|"tgz")
            tar -xzf "$archive" -C "$destination"
            ;;
        "tar.bz2")
            tar -xjf "$archive" -C "$destination"
            ;;
        *)
            print_error "Unsupported archive type: $archive_type"
            return 1
            ;;
    esac
}

setup_directories() {
    print_header "Setting up directories"
    
    # Create models directory structure
    mkdir -p "${MODELS_DIR}"/{vosk,deepspeech,mozilla-tts}
    mkdir -p "${MODELS_DIR}/vosk/models"
    mkdir -p "${MODELS_DIR}/mozilla-tts"/{tacotron2,hifigan}
    
    # Create logs directory
    mkdir -p "${ARIA_ROOT}/logs"
    
    print_success "Directory structure created"
}

check_prerequisites() {
    print_header "Checking prerequisites"
    
    # Check required commands
    local required_commands=("python3" "pip3")
    for cmd in "${required_commands[@]}"; do
        if ! check_command $cmd; then
            print_error "Missing required command: $cmd"
            exit 1
        fi
    done
    
    # Check Python version
    if ! check_python_version; then
        exit 1
    fi
    
    # Check for download utilities
    if ! command -v wget &> /dev/null && ! command -v curl &> /dev/null; then
        print_error "Either wget or curl is required for downloading"
        exit 1
    fi
    
    # Check for extraction utilities
    if ! command -v unzip &> /dev/null; then
        print_warning "unzip is recommended for extracting model archives"
    fi
    
    print_success "Prerequisites check passed"
}

install_python_dependencies() {
    print_header "Installing Python dependencies"
    
    # Create virtual environment if it doesn't exist
    if [ ! -d "${ARIA_ROOT}/venv-speech" ]; then
        print_info "Creating virtual environment for speech services..."
        python3 -m venv "${ARIA_ROOT}/venv-speech"
    fi
    
    # Activate virtual environment
    source "${ARIA_ROOT}/venv-speech/bin/activate"
    
    # Upgrade pip
    pip install --upgrade pip
    
    # Install core dependencies
    print_info "Installing core dependencies..."
    pip install \
        fastapi \
        uvicorn \
        websockets \
        numpy \
        librosa \
        soundfile \
        pydantic \
        python-multipart \
        redis \
        aioredis \
        python-dotenv
    
    # Install Mozilla TTS (Coqui TTS)
    print_info "Installing Mozilla TTS (Coqui TTS)..."
    pip install TTS
    
    # Install Vosk
    print_info "Installing Vosk..."
    pip install vosk
    
    # Install DeepSpeech
    print_info "Installing DeepSpeech..."
    pip install deepspeech==0.9.3
    
    # Install audio processing libraries
    print_info "Installing audio processing libraries..."
    pip install \
        pyaudio \
        webrtcvad \
        scipy \
        torch \
        torchaudio
    
    print_success "Python dependencies installed"
}

download_vosk_models() {
    print_header "Downloading Vosk models"
    
    local vosk_model_dir="${MODELS_DIR}/vosk/models"
    local vosk_zip="${MODELS_DIR}/vosk/vosk-model-en-us.zip"
    
    if [ -d "${vosk_model_dir}/vosk-model-en-us-0.22" ]; then
        print_warning "Vosk model already exists, skipping download"
        return 0
    fi
    
    # Download Vosk model
    download_with_progress "$VOSK_MODEL_URL" "$vosk_zip" "$VOSK_MODEL_SIZE"
    
    # Extract Vosk model
    extract_archive "$vosk_zip" "$vosk_model_dir"
    
    # Clean up archive
    rm "$vosk_zip"
    
    # Verify extraction
    if [ -d "${vosk_model_dir}/vosk-model-en-us-0.22" ]; then
        print_success "Vosk model downloaded and extracted successfully"
    else
        print_error "Failed to extract Vosk model properly"
        return 1
    fi
}

download_deepspeech_models() {
    print_header "Downloading DeepSpeech models"
    
    local deepspeech_model_dir="${MODELS_DIR}/deepspeech"
    local model_file="${deepspeech_model_dir}/deepspeech-0.9.3-models.pbmm"
    local scorer_file="${deepspeech_model_dir}/deepspeech-0.9.3-models.scorer"
    
    if [ -f "$model_file" ] && [ -f "$scorer_file" ]; then
        print_warning "DeepSpeech models already exist, skipping download"
        return 0
    fi
    
    # Download DeepSpeech model
    if [ ! -f "$model_file" ]; then
        download_with_progress "$DEEPSPEECH_MODEL_URL" "$model_file" "188MB"
    fi
    
    # Download DeepSpeech scorer
    if [ ! -f "$scorer_file" ]; then
        download_with_progress "$DEEPSPEECH_SCORER_URL" "$scorer_file" "953MB"
    fi
    
    print_success "DeepSpeech models downloaded successfully"
}

download_mozilla_tts_models() {
    print_header "Downloading Mozilla TTS models"
    
    local tacotron2_dir="${MODELS_DIR}/mozilla-tts/tacotron2"
    local hifigan_dir="${MODELS_DIR}/mozilla-tts/hifigan"
    
    # Download and extract Tacotron2 model
    if [ ! -f "${tacotron2_dir}/config.json" ]; then
        print_info "Downloading Tacotron2 model..."
        local tacotron2_zip="${MODELS_DIR}/mozilla-tts/tacotron2.zip"
        download_with_progress "$MOZILLA_TTS_TACOTRON2_URL" "$tacotron2_zip" "140MB"
        extract_archive "$tacotron2_zip" "$tacotron2_dir"
        rm "$tacotron2_zip"
    else
        print_warning "Tacotron2 model already exists, skipping"
    fi
    
    # Download and extract HiFi-GAN model
    if [ ! -f "${hifigan_dir}/config.json" ]; then
        print_info "Downloading HiFi-GAN model..."
        local hifigan_zip="${MODELS_DIR}/mozilla-tts/hifigan.zip"
        download_with_progress "$MOZILLA_TTS_HIFIGAN_URL" "$hifigan_zip" "52MB"
        extract_archive "$hifigan_zip" "$hifigan_dir"
        rm "$hifigan_zip"
    else
        print_warning "HiFi-GAN model already exists, skipping"
    fi
    
    print_success "Mozilla TTS models downloaded successfully"
}

create_environment_files() {
    print_header "Creating environment configuration files"
    
    # Speech service environment
    local speech_env="${SPEECH_SERVICE_DIR}/.env"
    if [ ! -f "$speech_env" ]; then
        cat > "$speech_env" << EOF
# Speech Service Configuration
VOSK_MODEL_PATH=${MODELS_DIR}/vosk/models/vosk-model-en-us-0.22
DEEPSPEECH_MODEL_PATH=${MODELS_DIR}/deepspeech/deepspeech-0.9.3-models.pbmm
DEEPSPEECH_SCORER_PATH=${MODELS_DIR}/deepspeech/deepspeech-0.9.3-models.scorer

# Service Configuration
SPEECH_SERVICE_HOST=localhost
SPEECH_SERVICE_PORT=8002
REDIS_URL=redis://localhost:6379/0

# Engine Configuration
DEFAULT_STT_ENGINE=vosk
ENABLE_DEEPSPEECH=true
ENABLE_VOSK=true

# Audio Configuration
SAMPLE_RATE=16000
AUDIO_CHUNK_SIZE=4096
VAD_AGGRESSIVENESS=2

# Logging
LOG_LEVEL=INFO
LOG_FILE=${ARIA_ROOT}/logs/speech-service.log
EOF
        print_success "Created speech service environment file"
    else
        print_warning "Speech service environment file already exists"
    fi
    
    # TTS service environment
    local tts_env="${TTS_SERVICE_DIR}/.env"
    if [ ! -f "$tts_env" ]; then
        cat > "$tts_env" << EOF
# Voice Synthesis Service Configuration
MOZILLA_TTS_MODEL_PATH=${MODELS_DIR}/mozilla-tts
TACOTRON2_CONFIG=${MODELS_DIR}/mozilla-tts/tacotron2/config.json
TACOTRON2_MODEL=${MODELS_DIR}/mozilla-tts/tacotron2/checkpoint.pth
HIFIGAN_CONFIG=${MODELS_DIR}/mozilla-tts/hifigan/config.json
HIFIGAN_MODEL=${MODELS_DIR}/mozilla-tts/hifigan/generator.pth

# Service Configuration
TTS_SERVICE_HOST=localhost
TTS_SERVICE_PORT=8003
REDIS_URL=redis://localhost:6379/1

# TTS Configuration
DEFAULT_TTS_ENGINE=mozilla
MOZILLA_TTS_LANGUAGE=en
MOZILLA_TTS_SPEAKER=ljspeech
AUDIO_OUTPUT_FORMAT=wav
SAMPLE_RATE=22050

# Cache Configuration
ENABLE_CACHE=true
CACHE_TTL=3600
MAX_CACHE_SIZE=1000

# Logging
LOG_LEVEL=INFO
LOG_FILE=${ARIA_ROOT}/logs/tts-service.log
EOF
        print_success "Created TTS service environment file"
    else
        print_warning "TTS service environment file already exists"
    fi
}

create_startup_scripts() {
    print_header "Creating startup scripts"
    
    # Speech service startup script
    cat > "${SPEECH_SERVICE_DIR}/start.sh" << 'EOF'
#!/bin/bash
cd "$(dirname "$0")"
source ../../venv-speech/bin/activate
echo "Starting Speech Service..."
python main.py
EOF
    
    chmod +x "${SPEECH_SERVICE_DIR}/start.sh"
    
    # TTS service startup script
    cat > "${TTS_SERVICE_DIR}/start.sh" << 'EOF'
#!/bin/bash
cd "$(dirname "$0")"
source ../../../venv-speech/bin/activate
echo "Starting TTS Service..."
python main.py
EOF
    
    chmod +x "${TTS_SERVICE_DIR}/start.sh"
    
    # Main startup script
    cat > "${ARIA_ROOT}/start_speech_services.sh" << EOF
#!/bin/bash

# ARIA Speech Services Startup Script
cd "\$(dirname "\$0")"

echo "🎤 Starting ARIA Open-Source Speech Services..."

# Check if Redis is running
if ! pgrep redis-server > /dev/null; then
    echo "⚠️  Redis is not running. Please start Redis first:"
    echo "   sudo systemctl start redis"
    echo "   or: redis-server"
    exit 1
fi

# Start speech service in background
echo "🔊 Starting Speech Service..."
cd backend/speech-service
./start.sh &
SPEECH_PID=\$!
echo "Speech Service started with PID: \$SPEECH_PID"

# Start TTS service in background
echo "🗣️  Starting TTS Service..."
cd ../ai-services/voice-synthesis-service
./start.sh &
TTS_PID=\$!
echo "TTS Service started with PID: \$TTS_PID"

# Return to root directory
cd ../../..

# Create PID file for cleanup
echo \$SPEECH_PID > speech_services.pid
echo \$TTS_PID >> speech_services.pid

echo "✅ All speech services started successfully!"
echo "   Speech Service: http://localhost:8002"
echo "   TTS Service: http://localhost:8003"
echo ""
echo "To stop services, run: ./stop_speech_services.sh"

# Wait for user interrupt
trap 'echo "Stopping services..."; kill \$SPEECH_PID \$TTS_PID 2>/dev/null; exit 0' INT
wait
EOF
    
    chmod +x "${ARIA_ROOT}/start_speech_services.sh"
    
    # Stop script
    cat > "${ARIA_ROOT}/stop_speech_services.sh" << 'EOF'
#!/bin/bash

echo "🛑 Stopping ARIA Speech Services..."

if [ -f "speech_services.pid" ]; then
    while read pid; do
        if kill -0 $pid 2>/dev/null; then
            echo "Stopping service with PID: $pid"
            kill $pid
        fi
    done < speech_services.pid
    rm speech_services.pid
    echo "✅ All services stopped"
else
    echo "⚠️  No PID file found. Attempting to kill by name..."
    pkill -f "speech-service/main.py"
    pkill -f "voice-synthesis-service/main.py"
    echo "✅ Services stopped"
fi
EOF
    
    chmod +x "${ARIA_ROOT}/stop_speech_services.sh"
    
    print_success "Startup scripts created"
}

create_test_scripts() {
    print_header "Creating test scripts"
    
    # Create test script for speech services
    cat > "${ARIA_ROOT}/test_speech_services.py" << 'EOF'
#!/usr/bin/env python3
"""
Test script for ARIA Open-Source Speech Services
Tests both STT (Vosk/DeepSpeech) and TTS (Mozilla TTS) services
"""

import asyncio
import websockets
import json
import requests
import wave
import numpy as np
import time
from pathlib import Path

# Service URLs
SPEECH_SERVICE_WS = "ws://localhost:8002/transcript/test-session"
TTS_SERVICE_URL = "http://localhost:8003/tts/synthesize"
TTS_SERVICE_WS = "ws://localhost:8003/tts/test-session"

def create_test_audio():
    """Create a simple test audio file"""
    # Generate 3 seconds of 440Hz sine wave (A note)
    sample_rate = 16000
    duration = 3.0
    frequency = 440.0
    
    t = np.linspace(0, duration, int(sample_rate * duration))
    audio_data = np.sin(2 * np.pi * frequency * t) * 0.5
    audio_data = (audio_data * 32767).astype(np.int16)
    
    # Save as WAV file
    test_file = Path("test_audio.wav")
    with wave.open(str(test_file), 'wb') as wav_file:
        wav_file.setnchannels(1)
        wav_file.setsampwidth(2)
        wav_file.setframerate(sample_rate)
        wav_file.writeframes(audio_data.tobytes())
    
    return test_file

async def test_speech_recognition():
    """Test STT service via WebSocket"""
    print("🎤 Testing Speech Recognition Service...")
    
    try:
        async with websockets.connect(SPEECH_SERVICE_WS) as websocket:
            # Send configuration
            config = {
                "type": "config",
                "engine": "vosk",
                "sample_rate": 16000
            }
            await websocket.send(json.dumps(config))
            
            # Create and send test audio
            test_file = create_test_audio()
            with open(test_file, 'rb') as f:
                audio_data = f.read()
            
            # Send audio in chunks
            chunk_size = 4096
            for i in range(0, len(audio_data), chunk_size):
                chunk = audio_data[i:i + chunk_size]
                await websocket.send(chunk)
                await asyncio.sleep(0.1)
            
            # Send end signal
            await websocket.send(json.dumps({"type": "end"}))
            
            # Receive results
            timeout = 10
            start_time = time.time()
            
            while time.time() - start_time < timeout:
                try:
                    response = await asyncio.wait_for(websocket.recv(), timeout=1.0)
                    result = json.loads(response)
                    print(f"   📝 Transcription: {result.get('text', 'No text')}")
                    if result.get('final', False):
                        break
                except asyncio.TimeoutError:
                    continue
                except Exception as e:
                    print(f"   ❌ Error: {e}")
                    break
            
            # Cleanup
            test_file.unlink(missing_ok=True)
            print("   ✅ Speech recognition test completed")
            
    except Exception as e:
        print(f"   ❌ Speech recognition test failed: {e}")

def test_text_to_speech():
    """Test TTS service via HTTP"""
    print("🗣️  Testing Text-to-Speech Service...")
    
    try:
        # Test text
        test_text = "Hello, this is a test of the Mozilla TTS system integrated with ARIA."
        
        # Send TTS request
        response = requests.post(
            TTS_SERVICE_URL,
            json={
                "text": test_text,
                "engine": "mozilla",
                "voice": "ljspeech",
                "format": "wav"
            },
            timeout=30
        )
        
        if response.status_code == 200:
            # Save audio file
            with open("test_tts_output.wav", "wb") as f:
                f.write(response.content)
            print(f"   ✅ TTS audio generated: test_tts_output.wav")
            print(f"   📊 Audio size: {len(response.content)} bytes")
        else:
            print(f"   ❌ TTS request failed: {response.status_code} - {response.text}")
            
    except Exception as e:
        print(f"   ❌ TTS test failed: {e}")

def test_service_health():
    """Test service health endpoints"""
    print("🏥 Testing Service Health...")
    
    services = [
        ("Speech Service", "http://localhost:8002/health"),
        ("TTS Service", "http://localhost:8003/health")
    ]
    
    for name, url in services:
        try:
            response = requests.get(url, timeout=5)
            if response.status_code == 200:
                health_data = response.json()
                print(f"   ✅ {name}: {health_data.get('status', 'OK')}")
            else:
                print(f"   ❌ {name}: HTTP {response.status_code}")
        except Exception as e:
            print(f"   ❌ {name}: Connection failed - {e}")

async def main():
    """Run all tests"""
    print("🧪 ARIA Speech Services Test Suite")
    print("=" * 40)
    
    # Test service health first
    test_service_health()
    print()
    
    # Test TTS
    test_text_to_speech()
    print()
    
    # Test STT
    await test_speech_recognition()
    print()
    
    print("🎯 All tests completed!")
    print("\nGenerated files:")
    print("  - test_tts_output.wav (TTS output)")
    print("\nTo clean up test files:")
    print("  rm -f test_audio.wav test_tts_output.wav")

if __name__ == "__main__":
    asyncio.run(main())
EOF
    
    chmod +x "${ARIA_ROOT}/test_speech_services.py"
    
    print_success "Test scripts created"
}

run_post_install_tests() {
    print_header "Running post-installation tests"
    
    # Activate virtual environment
    source "${ARIA_ROOT}/venv-speech/bin/activate"
    
    # Test model loading
    print_info "Testing Vosk model loading..."
    python3 -c "
import vosk
import json
model_path = '${MODELS_DIR}/vosk/models/vosk-model-en-us-0.22'
try:
    model = vosk.Model(model_path)
    print('✅ Vosk model loaded successfully')
except Exception as e:
    print(f'❌ Failed to load Vosk model: {e}')
"
    
    print_info "Testing DeepSpeech model loading..."
    python3 -c "
import deepspeech
model_path = '${MODELS_DIR}/deepspeech/deepspeech-0.9.3-models.pbmm'
try:
    model = deepspeech.Model(model_path)
    print('✅ DeepSpeech model loaded successfully')
except Exception as e:
    print(f'❌ Failed to load DeepSpeech model: {e}')
"
    
    print_info "Testing Mozilla TTS loading..."
    python3 -c "
try:
    from TTS.api import TTS
    tts = TTS('tts_models/en/ljspeech/tacotron2-DDC')
    print('✅ Mozilla TTS loaded successfully')
except Exception as e:
    print(f'❌ Failed to load Mozilla TTS: {e}')
"
    
    print_success "Post-installation tests completed"
}

show_completion_message() {
    print_header "Setup Complete!"
    
    echo -e "${GREEN}"
    echo "🎉 ARIA Open-Source Speech Services Setup Complete!"
    echo ""
    echo "✅ Installed Components:"
    echo "   • Mozilla TTS (Tacotron2 + HiFi-GAN)"
    echo "   • Vosk Speech Recognition"
    echo "   • DeepSpeech Speech Recognition"
    echo "   • Python dependencies"
    echo "   • Configuration files"
    echo "   • Startup scripts"
    echo ""
    echo "📁 Directory Structure:"
    echo "   • Models: ${MODELS_DIR}"
    echo "   • Logs: ${ARIA_ROOT}/logs"
    echo "   • Virtual Environment: ${ARIA_ROOT}/venv-speech"
    echo ""
    echo "🚀 Next Steps:"
    echo "   1. Start Redis server: sudo systemctl start redis"
    echo "   2. Start speech services: ./start_speech_services.sh"
    echo "   3. Test services: python3 test_speech_services.py"
    echo "   4. Start ARIA frontend to test full integration"
    echo ""
    echo "📊 Service Endpoints:"
    echo "   • Speech Service: http://localhost:8002"
    echo "   • TTS Service: http://localhost:8003"
    echo "   • WebSocket STT: ws://localhost:8002/transcript/{session_id}"
    echo "   • WebSocket TTS: ws://localhost:8003/tts/{session_id}"
    echo ""
    echo "🔧 Configuration:"
    echo "   • Speech Service: ${SPEECH_SERVICE_DIR}/.env"
    echo "   • TTS Service: ${TTS_SERVICE_DIR}/.env"
    echo ""
    echo "📖 For troubleshooting, check:"
    echo "   • ${ARIA_ROOT}/logs/speech-service.log"
    echo "   • ${ARIA_ROOT}/logs/tts-service.log"
    echo -e "${NC}"
}

# Main execution
main() {
    print_header "ARIA Open-Source Speech Services Setup"
    print_info "This script will install and configure Mozilla TTS and Vosk/DeepSpeech"
    print_info "to replace Google Cloud TTS/STT APIs in ARIA."
    print_info ""
    print_warning "This will download approximately 3GB of model files."
    print_info ""
    read -p "Do you want to continue? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_info "Setup cancelled."
        exit 0
    fi
    
    # Run setup steps
    check_prerequisites
    setup_directories
    install_python_dependencies
    download_vosk_models
    download_deepspeech_models
    download_mozilla_tts_models
    create_environment_files
    create_startup_scripts
    create_test_scripts
    run_post_install_tests
    show_completion_message
}

# Handle script interruption
trap 'print_error "Setup interrupted by user"; exit 130' INT

# Run main function
main "$@"
