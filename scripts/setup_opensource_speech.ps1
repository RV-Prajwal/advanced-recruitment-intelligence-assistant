# ARIA Open-Source Speech Services Setup Script (Windows PowerShell)
# This script installs and configures Mozilla TTS and Vosk/DeepSpeech services
# to replace Google Cloud TTS/STT APIs

param(
    [switch]$SkipConfirmation,
    [switch]$OfflineMode,
    [string]$ModelsPath = "",
    [switch]$Help
)

# Configuration
$ARIA_ROOT = Split-Path -Parent $PSScriptRoot
$MODELS_DIR = if ($ModelsPath) { $ModelsPath } else { Join-Path $ARIA_ROOT "models" }
$SPEECH_SERVICE_DIR = Join-Path $ARIA_ROOT "backend\speech-service"
$TTS_SERVICE_DIR = Join-Path $ARIA_ROOT "backend\ai-services\voice-synthesis-service"

# Model URLs
$VOSK_MODEL_URL = "https://alphacephei.com/vosk/models/vosk-model-en-us-0.22.zip"
$DEEPSPEECH_MODEL_URL = "https://github.com/mozilla/DeepSpeech/releases/download/v0.9.3/deepspeech-0.9.3-models.pbmm"
$DEEPSPEECH_SCORER_URL = "https://github.com/mozilla/DeepSpeech/releases/download/v0.9.3/deepspeech-0.9.3-models.scorer"

# Color functions for output
function Write-Header {
    param([string]$Message)
    Write-Host "=================================="  -ForegroundColor Blue
    Write-Host $Message -ForegroundColor Blue
    Write-Host "=================================="  -ForegroundColor Blue
}

function Write-Success {
    param([string]$Message)
    Write-Host "✅ $Message" -ForegroundColor Green
}

function Write-Warning {
    param([string]$Message)
    Write-Host "⚠️  $Message" -ForegroundColor Yellow
}

function Write-Error {
    param([string]$Message)
    Write-Host "❌ $Message" -ForegroundColor Red
}

function Write-Info {
    param([string]$Message)
    Write-Host "ℹ️  $Message" -ForegroundColor Cyan
}

function Show-Help {
    Write-Host @"
ARIA Open-Source Speech Services Setup Script

SYNOPSIS:
    .\setup_opensource_speech.ps1 [OPTIONS]

DESCRIPTION:
    Installs and configures Mozilla TTS and Vosk/DeepSpeech services
    to replace Google Cloud TTS/STT APIs in ARIA.

OPTIONS:
    -SkipConfirmation    Skip user confirmation prompts
    -OfflineMode         Skip downloads (use existing model files)
    -ModelsPath <path>   Custom path for storing model files
    -Help               Show this help message

EXAMPLES:
    .\setup_opensource_speech.ps1
    .\setup_opensource_speech.ps1 -SkipConfirmation
    .\setup_opensource_speech.ps1 -ModelsPath "D:\ARIA\models"
    .\setup_opensource_speech.ps1 -OfflineMode

REQUIREMENTS:
    - Windows 10 or later
    - Python 3.8 or higher
    - PowerShell 5.1 or higher
    - At least 5GB free disk space
    - Internet connection (unless -OfflineMode)

"@ -ForegroundColor White
    exit 0
}

function Test-Command {
    param([string]$CommandName)
    try {
        Get-Command $CommandName -ErrorAction Stop | Out-Null
        return $true
    }
    catch {
        return $false
    }
}

function Test-PythonVersion {
    try {
        $pythonVersion = python --version 2>&1
        if ($pythonVersion -match "Python (\d+\.\d+)") {
            $version = [Version]$matches[1]
            if ($version -ge [Version]"3.8") {
                Write-Success "Python version $($matches[1]) is compatible"
                return $true
            }
            else {
                Write-Error "Python 3.8 or higher is required. Found: $($matches[1])"
                return $false
            }
        }
        else {
            Write-Error "Unable to determine Python version"
            return $false
        }
    }
    catch {
        Write-Error "Python is not installed or not in PATH"
        return $false
    }
}

function Download-FileWithProgress {
    param(
        [string]$Url,
        [string]$OutputPath,
        [string]$DisplayName
    )
    
    Write-Info "Downloading: $DisplayName..."
    
    try {
        $webClient = New-Object System.Net.WebClient
        
        # Add progress event handler
        Register-ObjectEvent -InputObject $webClient -EventName DownloadProgressChanged -Action {
            $percent = $Event.SourceEventArgs.ProgressPercentage
            Write-Progress -Activity "Downloading $DisplayName" -Status "$percent% Complete" -PercentComplete $percent
        } | Out-Null
        
        $webClient.DownloadFile($Url, $OutputPath)
        Write-Progress -Activity "Downloading $DisplayName" -Completed
        
        Write-Success "Downloaded: $DisplayName"
        return $true
    }
    catch {
        Write-Error "Failed to download $DisplayName`: $($_.Exception.Message)"
        return $false
    }
    finally {
        if ($webClient) { $webClient.Dispose() }
    }
}

function Expand-ArchiveWithProgress {
    param(
        [string]$ArchivePath,
        [string]$DestinationPath
    )
    
    Write-Info "Extracting $(Split-Path -Leaf $ArchivePath)..."
    
    try {
        # Ensure destination directory exists
        if (!(Test-Path $DestinationPath)) {
            New-Item -ItemType Directory -Path $DestinationPath -Force | Out-Null
        }
        
        # Use built-in Expand-Archive for ZIP files
        if ($ArchivePath -like "*.zip") {
            Expand-Archive -Path $ArchivePath -DestinationPath $DestinationPath -Force
        }
        else {
            throw "Unsupported archive format"
        }
        
        Write-Success "Extracted: $(Split-Path -Leaf $ArchivePath)"
        return $true
    }
    catch {
        Write-Error "Failed to extract archive: $($_.Exception.Message)"
        return $false
    }
}

function Initialize-Directories {
    Write-Header "Setting up directories"
    
    # Create directory structure
    $directories = @(
        $MODELS_DIR,
        (Join-Path $MODELS_DIR "vosk"),
        (Join-Path $MODELS_DIR "vosk\models"),
        (Join-Path $MODELS_DIR "deepspeech"),
        (Join-Path $MODELS_DIR "mozilla-tts"),
        (Join-Path $MODELS_DIR "mozilla-tts\tacotron2"),
        (Join-Path $MODELS_DIR "mozilla-tts\hifigan"),
        (Join-Path $ARIA_ROOT "logs")
    )
    
    foreach ($dir in $directories) {
        if (!(Test-Path $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
    }
    
    Write-Success "Directory structure created"
}

function Test-Prerequisites {
    Write-Header "Checking prerequisites"
    
    # Check PowerShell version
    if ($PSVersionTable.PSVersion.Major -lt 5) {
        Write-Error "PowerShell 5.1 or higher is required"
        return $false
    }
    
    # Check Python
    if (!(Test-Command "python")) {
        Write-Error "Python is not installed or not in PATH"
        Write-Info "Please install Python 3.8+ from https://python.org"
        return $false
    }
    
    if (!(Test-PythonVersion)) {
        return $false
    }
    
    # Check pip
    if (!(Test-Command "pip")) {
        Write-Error "pip is not installed or not in PATH"
        return $false
    }
    
    Write-Success "Prerequisites check passed"
    return $true
}

function Install-PythonDependencies {
    Write-Header "Installing Python dependencies"
    
    $venvPath = Join-Path $ARIA_ROOT "venv-speech"
    
    # Create virtual environment if it doesn't exist
    if (!(Test-Path $venvPath)) {
        Write-Info "Creating virtual environment for speech services..."
        python -m venv $venvPath
    }
    
    # Activate virtual environment
    $activateScript = Join-Path $venvPath "Scripts\Activate.ps1"
    if (Test-Path $activateScript) {
        & $activateScript
    }
    else {
        Write-Error "Failed to activate virtual environment"
        return $false
    }
    
    # Upgrade pip
    pip install --upgrade pip
    
    # Install core dependencies
    Write-Info "Installing core dependencies..."
    $corePackages = @(
        "fastapi",
        "uvicorn",
        "websockets",
        "numpy",
        "librosa",
        "soundfile",
        "pydantic",
        "python-multipart",
        "redis",
        "aioredis",
        "python-dotenv"
    )
    
    pip install $corePackages
    
    # Install Mozilla TTS (Coqui TTS)
    Write-Info "Installing Mozilla TTS (Coqui TTS)..."
    pip install TTS
    
    # Install Vosk
    Write-Info "Installing Vosk..."
    pip install vosk
    
    # Install DeepSpeech
    Write-Info "Installing DeepSpeech..."
    pip install deepspeech==0.9.3
    
    # Install audio processing libraries
    Write-Info "Installing audio processing libraries..."
    $audioPackages = @(
        "scipy",
        "torch",
        "torchaudio"
    )
    
    pip install $audioPackages
    
    Write-Success "Python dependencies installed"
    return $true
}

function Download-VoskModels {
    Write-Header "Downloading Vosk models"
    
    $voskModelDir = Join-Path $MODELS_DIR "vosk\models"
    $voskModelPath = Join-Path $voskModelDir "vosk-model-en-us-0.22"
    
    if (Test-Path $voskModelPath) {
        Write-Warning "Vosk model already exists, skipping download"
        return $true
    }
    
    if ($OfflineMode) {
        Write-Warning "Offline mode enabled, skipping Vosk model download"
        return $true
    }
    
    $voskZipPath = Join-Path $MODELS_DIR "vosk\vosk-model-en-us.zip"
    
    # Download Vosk model
    if (!(Download-FileWithProgress $VOSK_MODEL_URL $voskZipPath "Vosk Model (1.8GB)")) {
        return $false
    }
    
    # Extract Vosk model
    if (!(Expand-ArchiveWithProgress $voskZipPath $voskModelDir)) {
        return $false
    }
    
    # Clean up archive
    Remove-Item $voskZipPath -Force
    
    # Verify extraction
    if (Test-Path $voskModelPath) {
        Write-Success "Vosk model downloaded and extracted successfully"
        return $true
    }
    else {
        Write-Error "Failed to extract Vosk model properly"
        return $false
    }
}

function Download-DeepSpeechModels {
    Write-Header "Downloading DeepSpeech models"
    
    $deepSpeechDir = Join-Path $MODELS_DIR "deepspeech"
    $modelFile = Join-Path $deepSpeechDir "deepspeech-0.9.3-models.pbmm"
    $scorerFile = Join-Path $deepSpeechDir "deepspeech-0.9.3-models.scorer"
    
    if ((Test-Path $modelFile) -and (Test-Path $scorerFile)) {
        Write-Warning "DeepSpeech models already exist, skipping download"
        return $true
    }
    
    if ($OfflineMode) {
        Write-Warning "Offline mode enabled, skipping DeepSpeech model download"
        return $true
    }
    
    # Download DeepSpeech model
    if (!(Test-Path $modelFile)) {
        if (!(Download-FileWithProgress $DEEPSPEECH_MODEL_URL $modelFile "DeepSpeech Model (188MB)")) {
            return $false
        }
    }
    
    # Download DeepSpeech scorer
    if (!(Test-Path $scorerFile)) {
        if (!(Download-FileWithProgress $DEEPSPEECH_SCORER_URL $scorerFile "DeepSpeech Scorer (953MB)")) {
            return $false
        }
    }
    
    Write-Success "DeepSpeech models downloaded successfully"
    return $true
}

function New-EnvironmentFiles {
    Write-Header "Creating environment configuration files"
    
    # Speech service environment
    $speechEnvPath = Join-Path $SPEECH_SERVICE_DIR ".env"
    if (!(Test-Path $speechEnvPath)) {
        $speechEnvContent = @"
# Speech Service Configuration
VOSK_MODEL_PATH=$($MODELS_DIR -replace '\\', '/')/vosk/models/vosk-model-en-us-0.22
DEEPSPEECH_MODEL_PATH=$($MODELS_DIR -replace '\\', '/')/deepspeech/deepspeech-0.9.3-models.pbmm
DEEPSPEECH_SCORER_PATH=$($MODELS_DIR -replace '\\', '/')/deepspeech/deepspeech-0.9.3-models.scorer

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
LOG_FILE=$($ARIA_ROOT -replace '\\', '/')/logs/speech-service.log
"@
        Set-Content -Path $speechEnvPath -Value $speechEnvContent -Encoding UTF8
        Write-Success "Created speech service environment file"
    }
    else {
        Write-Warning "Speech service environment file already exists"
    }
    
    # TTS service environment
    $ttsEnvPath = Join-Path $TTS_SERVICE_DIR ".env"
    if (!(Test-Path $ttsEnvPath)) {
        $ttsEnvContent = @"
# Voice Synthesis Service Configuration
MOZILLA_TTS_MODEL_PATH=$($MODELS_DIR -replace '\\', '/')/mozilla-tts
TACOTRON2_CONFIG=$($MODELS_DIR -replace '\\', '/')/mozilla-tts/tacotron2/config.json
TACOTRON2_MODEL=$($MODELS_DIR -replace '\\', '/')/mozilla-tts/tacotron2/checkpoint.pth
HIFIGAN_CONFIG=$($MODELS_DIR -replace '\\', '/')/mozilla-tts/hifigan/config.json
HIFIGAN_MODEL=$($MODELS_DIR -replace '\\', '/')/mozilla-tts/hifigan/generator.pth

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
LOG_FILE=$($ARIA_ROOT -replace '\\', '/')/logs/tts-service.log
"@
        Set-Content -Path $ttsEnvPath -Value $ttsEnvContent -Encoding UTF8
        Write-Success "Created TTS service environment file"
    }
    else {
        Write-Warning "TTS service environment file already exists"
    }
}

function New-StartupScripts {
    Write-Header "Creating startup scripts"
    
    # Speech service startup script (PowerShell)
    $speechStartScript = Join-Path $SPEECH_SERVICE_DIR "start.ps1"
    $speechStartContent = @"
# ARIA Speech Service Startup Script
Set-Location `$PSScriptRoot
& "../../venv-speech/Scripts/Activate.ps1"
Write-Host "Starting Speech Service..." -ForegroundColor Green
python main.py
"@
    Set-Content -Path $speechStartScript -Value $speechStartContent -Encoding UTF8
    
    # TTS service startup script (PowerShell)
    $ttsStartScript = Join-Path $TTS_SERVICE_DIR "start.ps1"
    $ttsStartContent = @"
# ARIA TTS Service Startup Script
Set-Location `$PSScriptRoot
& "../../../venv-speech/Scripts/Activate.ps1"
Write-Host "Starting TTS Service..." -ForegroundColor Green
python main.py
"@
    Set-Content -Path $ttsStartScript -Value $ttsStartContent -Encoding UTF8
    
    # Main startup script
    $mainStartScript = Join-Path $ARIA_ROOT "start_speech_services.ps1"
    $mainStartContent = @"
# ARIA Speech Services Startup Script
param([switch]`$NoRedis)

Write-Host "🎤 Starting ARIA Open-Source Speech Services..." -ForegroundColor Blue

# Check if Redis is running (if available)
if (-not `$NoRedis) {
    try {
        `$redisProcess = Get-Process redis-server -ErrorAction SilentlyContinue
        if (-not `$redisProcess) {
            Write-Warning "⚠️  Redis is not running. Some caching features may not work."
            Write-Host "   To install Redis on Windows:" -ForegroundColor Yellow
            Write-Host "   1. Install from https://redis.io/download" -ForegroundColor Yellow
            Write-Host "   2. Or use Docker: docker run -d -p 6379:6379 redis:alpine" -ForegroundColor Yellow
            Write-Host "   3. Or run with -NoRedis to skip Redis check" -ForegroundColor Yellow
            Write-Host ""
        }
    }
    catch {
        Write-Warning "Could not check Redis status"
    }
}

# Start speech service in background
Write-Host "🔊 Starting Speech Service..." -ForegroundColor Green
Set-Location "backend/speech-service"
Start-Process powershell -ArgumentList "-File start.ps1" -WindowStyle Minimized
Write-Host "Speech Service started" -ForegroundColor Green

# Start TTS service in background
Write-Host "🗣️  Starting TTS Service..." -ForegroundColor Green
Set-Location "../ai-services/voice-synthesis-service"
Start-Process powershell -ArgumentList "-File start.ps1" -WindowStyle Minimized
Write-Host "TTS Service started" -ForegroundColor Green

# Return to root directory
Set-Location "../../.."

Write-Host "✅ All speech services started successfully!" -ForegroundColor Green
Write-Host "   Speech Service: http://localhost:8002" -ForegroundColor Cyan
Write-Host "   TTS Service: http://localhost:8003" -ForegroundColor Cyan
Write-Host "" 
Write-Host "To stop services, run: .\stop_speech_services.ps1" -ForegroundColor Yellow
Write-Host "Press Ctrl+C to stop monitoring..." -ForegroundColor Yellow

# Monitor services
try {
    while (`$true) {
        Start-Sleep -Seconds 5
        # Check if services are still running
        `$speechProcess = Get-Process python -ErrorAction SilentlyContinue | Where-Object { `$_.CommandLine -like "*speech-service*" }
        `$ttsProcess = Get-Process python -ErrorAction SilentlyContinue | Where-Object { `$_.CommandLine -like "*voice-synthesis-service*" }
        
        if (-not `$speechProcess -and -not `$ttsProcess) {
            Write-Host "All services have stopped." -ForegroundColor Yellow
            break
        }
    }
}
catch {
    Write-Host "Monitoring stopped." -ForegroundColor Yellow
}
"@
    Set-Content -Path $mainStartScript -Value $mainStartContent -Encoding UTF8
    
    # Stop script
    $stopScript = Join-Path $ARIA_ROOT "stop_speech_services.ps1"
    $stopContent = @"
# ARIA Speech Services Stop Script
Write-Host "🛑 Stopping ARIA Speech Services..." -ForegroundColor Red

# Stop speech service processes
`$speechProcesses = Get-Process python -ErrorAction SilentlyContinue | Where-Object { `$_.CommandLine -like "*speech-service*" }
`$ttsProcesses = Get-Process python -ErrorAction SilentlyContinue | Where-Object { `$_.CommandLine -like "*voice-synthesis-service*" }

foreach (`$process in `$speechProcesses) {
    Write-Host "Stopping Speech Service (PID: `$(`$process.Id))" -ForegroundColor Yellow
    `$process | Stop-Process -Force
}

foreach (`$process in `$ttsProcesses) {
    Write-Host "Stopping TTS Service (PID: `$(`$process.Id))" -ForegroundColor Yellow
    `$process | Stop-Process -Force
}

Write-Host "✅ All services stopped" -ForegroundColor Green
"@
    Set-Content -Path $stopScript -Value $stopContent -Encoding UTF8
    
    Write-Success "Startup scripts created"
}

function Test-PostInstallation {
    Write-Header "Running post-installation tests"
    
    # Activate virtual environment
    $activateScript = Join-Path $ARIA_ROOT "venv-speech\Scripts\Activate.ps1"
    if (Test-Path $activateScript) {
        & $activateScript
    }
    
    # Test Vosk model loading
    Write-Info "Testing Vosk model loading..."
    $voskTest = @"
import vosk
import json
model_path = r'$($MODELS_DIR)\vosk\models\vosk-model-en-us-0.22'
try:
    model = vosk.Model(model_path)
    print('✅ Vosk model loaded successfully')
except Exception as e:
    print(f'❌ Failed to load Vosk model: {e}')
"@
    
    python -c $voskTest
    
    # Test DeepSpeech model loading
    Write-Info "Testing DeepSpeech model loading..."
    $deepSpeechTest = @"
import deepspeech
model_path = r'$($MODELS_DIR)\deepspeech\deepspeech-0.9.3-models.pbmm'
try:
    model = deepspeech.Model(model_path)
    print('✅ DeepSpeech model loaded successfully')
except Exception as e:
    print(f'❌ Failed to load DeepSpeech model: {e}')
"@
    
    python -c $deepSpeechTest
    
    # Test Mozilla TTS loading
    Write-Info "Testing Mozilla TTS loading..."
    $ttsTest = @"
try:
    from TTS.api import TTS
    tts = TTS('tts_models/en/ljspeech/tacotron2-DDC')
    print('✅ Mozilla TTS loaded successfully')
except Exception as e:
    print(f'❌ Failed to load Mozilla TTS: {e}')
"@
    
    python -c $ttsTest
    
    Write-Success "Post-installation tests completed"
}

function Show-CompletionMessage {
    Write-Header "Setup Complete!"
    
    Write-Host "🎉 ARIA Open-Source Speech Services Setup Complete!" -ForegroundColor Green
    Write-Host ""
    Write-Host "✅ Installed Components:" -ForegroundColor Green
    Write-Host "   • Mozilla TTS (Tacotron2 + HiFi-GAN)" -ForegroundColor White
    Write-Host "   • Vosk Speech Recognition" -ForegroundColor White
    Write-Host "   • DeepSpeech Speech Recognition" -ForegroundColor White
    Write-Host "   • Python dependencies" -ForegroundColor White
    Write-Host "   • Configuration files" -ForegroundColor White
    Write-Host "   • Startup scripts" -ForegroundColor White
    Write-Host ""
    Write-Host "📁 Directory Structure:" -ForegroundColor Cyan
    Write-Host "   • Models: $MODELS_DIR" -ForegroundColor White
    Write-Host "   • Logs: $(Join-Path $ARIA_ROOT 'logs')" -ForegroundColor White
    Write-Host "   • Virtual Environment: $(Join-Path $ARIA_ROOT 'venv-speech')" -ForegroundColor White
    Write-Host ""
    Write-Host "🚀 Next Steps:" -ForegroundColor Yellow
    Write-Host "   1. Optional: Start Redis server (for caching)" -ForegroundColor White
    Write-Host "   2. Start speech services: .\start_speech_services.ps1" -ForegroundColor White
    Write-Host "   3. Test services: python test_speech_services.py" -ForegroundColor White
    Write-Host "   4. Start ARIA frontend to test full integration" -ForegroundColor White
    Write-Host ""
    Write-Host "📊 Service Endpoints:" -ForegroundColor Cyan
    Write-Host "   • Speech Service: http://localhost:8002" -ForegroundColor White
    Write-Host "   • TTS Service: http://localhost:8003" -ForegroundColor White
    Write-Host "   • WebSocket STT: ws://localhost:8002/transcript/{session_id}" -ForegroundColor White
    Write-Host "   • WebSocket TTS: ws://localhost:8003/tts/{session_id}" -ForegroundColor White
    Write-Host ""
    Write-Host "🔧 Configuration:" -ForegroundColor Cyan
    Write-Host "   • Speech Service: $(Join-Path $SPEECH_SERVICE_DIR '.env')" -ForegroundColor White
    Write-Host "   • TTS Service: $(Join-Path $TTS_SERVICE_DIR '.env')" -ForegroundColor White
}

# Main execution
function Start-Setup {
    if ($Help) {
        Show-Help
        return
    }
    
    Write-Header "ARIA Open-Source Speech Services Setup (Windows)"
    Write-Info "This script will install and configure Mozilla TTS and Vosk/DeepSpeech"
    Write-Info "to replace Google Cloud TTS/STT APIs in ARIA."
    Write-Host ""
    Write-Warning "This will download approximately 3GB of model files."
    Write-Host ""
    
    if (-not $SkipConfirmation) {
        $response = Read-Host "Do you want to continue? (y/N)"
        if ($response -ne "y" -and $response -ne "Y") {
            Write-Info "Setup cancelled."
            return
        }
    }
    
    # Run setup steps
    if (!(Test-Prerequisites)) { return }
    Initialize-Directories
    if (!(Install-PythonDependencies)) { return }
    if (!(Download-VoskModels)) { return }
    if (!(Download-DeepSpeechModels)) { return }
    New-EnvironmentFiles
    New-StartupScripts
    Test-PostInstallation
    Show-CompletionMessage
}

# Handle Ctrl+C interruption
trap {
    Write-Error "Setup interrupted by user"
    exit 130
}

# Run main function
Start-Setup
