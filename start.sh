#!/bin/bash

# ARIA Platform - Start Script with SSL
# Starts all services natively with HTTPS/SSL enabled

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

# Configuration
ARIA_ROOT=$(pwd)
LOGS_DIR="$ARIA_ROOT/logs"
PID_DIR="$ARIA_ROOT/pids"
VENV_DIR="$ARIA_ROOT/.venv"

# Service ports
FRONTEND_PORT=4200
USER_MGMT_PORT=8080
INTERVIEW_PORT=8081
ADAPTIVE_PORT=8001
SPEECH_PORT=8002

# AI Services ports
AI_ANALYTICS_PORT=8003
MOZILLA_TTS_PORT=8004
JOB_ANALYZER_PORT=8005
AI_AVATAR_PORT=8006
VOICE_SYNTHESIS_PORT=8007
VOICE_ISOLATION_PORT=8008

print_banner() {
    echo ""
    echo -e "${PURPLE}================================================================${NC}"
    echo -e "${PURPLE}                                                                ${NC}"
    echo -e "${PURPLE}     █████╗ ██████╗ ██╗ █████╗     ███████╗████████╗ █████╗ ██████╗ ████████╗     ${NC}"
    echo -e "${PURPLE}    ██╔══██╗██╔══██╗██║██╔══██╗    ██╔════╝╚══██╔══╝██╔══██╗██╔══██╗╚══██╔══╝    ${NC}"
    echo -e "${PURPLE}    ███████║██████╔╝██║███████║    ███████╗   ██║   ███████║██████╔╝   ██║       ${NC}"
    echo -e "${PURPLE}    ██╔══██║██╔══██╗██║██╔══██║    ╚════██║   ██║   ██╔══██║██╔══██╗   ██║       ${NC}"
    echo -e "${PURPLE}    ██║  ██║██║  ██║██║██║  ██║    ███████║   ██║   ██║  ██║██║  ██║   ██║       ${NC}"
    echo -e "${PURPLE}    ╚═╝  ╚═╝╚═╝  ╚═╝╚═╝╚═╝  ╚═╝    ╚══════╝   ╚═╝   ╚═╝  ╚═╝╚═╝  ╚═╝   ╚═╝       ${NC}"
    echo -e "${PURPLE}                                                                ${NC}"
    echo -e "${PURPLE}                 Native Startup with SSL Enabled               ${NC}"
    echo -e "${PURPLE}                                                                ${NC}"
    echo -e "${PURPLE}================================================================${NC}"
    echo ""
}

log_info() {
    echo -e "${GREEN}✅ $1${NC}"
}

log_warn() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

log_error() {
    echo -e "${RED}❌ $1${NC}"
}

log_progress() {
    echo -e "${BLUE}🚀 $1${NC}"
}

check_prerequisites() {
    echo -e "${BLUE}Checking Prerequisites...${NC}"
    
    # Check required tools
    local missing=()
    
    command -v node >/dev/null 2>&1 || missing+=("Node.js")
    command -v npm >/dev/null 2>&1 || missing+=("npm")
    command -v python3 >/dev/null 2>&1 || missing+=("Python 3")
    command -v java >/dev/null 2>&1 || missing+=("Java")
    command -v mvn >/dev/null 2>&1 || missing+=("Maven")
    command -v mysql >/dev/null 2>&1 || missing+=("MySQL")
    
    if [ ${#missing[@]} -ne 0 ]; then
        log_error "Missing required tools: ${missing[*]}"
        echo "Please install missing tools using brew:"
        for tool in "${missing[@]}"; do
            case $tool in
                "Node.js"|"npm") echo "  brew install node" ;;
                "Python 3") echo "  brew install python" ;;
                "Java") echo "  brew install openjdk@17" ;;
                "Maven") echo "  brew install maven" ;;
                "MySQL") echo "  brew install mysql" ;;
            esac
        done
        exit 1
    fi
    
    log_info "All prerequisites found"
}

setup_environment() {
    log_progress "Setting up environment..."
    
    # Create directories
    mkdir -p "$LOGS_DIR" "$PID_DIR"
    
    # Setup Python virtual environment
    if [ ! -d "$VENV_DIR" ]; then
        log_progress "Creating Python virtual environment..."
        python3 -m venv "$VENV_DIR"
    fi
    
    # Activate virtual environment
    source "$VENV_DIR/bin/activate"
    log_info "Python virtual environment activated"
    
    # Install dependencies
    log_progress "Installing Python dependencies..."
    for service in "adaptive-engine" "speech-service" "ai-services/analytics-service"; do
        if [ -d "$service" ] && [ -f "$service/requirements.txt" ]; then
            cd "$service"
            pip install -q -r requirements.txt
            cd "$ARIA_ROOT"
        fi
    done
    
    # Install frontend dependencies
    if [ -f "frontend/package.json" ]; then
        log_progress "Installing frontend dependencies..."
        cd frontend
        npm install --silent
        cd "$ARIA_ROOT"
    fi
    
    log_info "Environment setup complete"
}

build_services() {
    log_progress "Building services..."
    
    # Build Java services
    if [ -f "backend/user-management-service/pom.xml" ]; then
        log_progress "Building User Management Service..."
        cd backend/user-management-service
        mvn package -DskipTests -q
        cd "$ARIA_ROOT"
    fi
    
    if [ -f "backend/interview-orchestrator-service/pom.xml" ]; then
        log_progress "Building Interview Orchestrator Service..."
        cd backend/interview-orchestrator-service
        mvn package -DskipTests -q
        cd "$ARIA_ROOT"
    fi
    
    log_info "Services built successfully"
}

start_redis() {
    log_progress "Starting Redis server..."
    
    if ! pgrep -f "redis-server" > /dev/null; then
        if command -v redis-server &> /dev/null; then
            redis-server --daemonize yes \
                        --port 6379 \
                        --bind 127.0.0.1 \
                        --maxmemory 256mb \
                        --maxmemory-policy allkeys-lru \
                        --logfile "$LOGS_DIR/redis-server.log"
            sleep 2
            log_info "Redis server started"
        else
            log_warn "Redis not found. Install with: brew install redis"
        fi
    else
        log_info "Redis server already running"
    fi
}

start_service() {
    local name="$1"
    local command="$2"
    local port="$3"
    local dir="$4"
    local log_file="$LOGS_DIR/${name}.log"
    local pid_file="$PID_DIR/${name}.pid"
    
    log_progress "Starting $name on port $port..."
    
    # Kill existing process
    if [ -f "$pid_file" ]; then
        local old_pid=$(cat "$pid_file")
        if kill -0 "$old_pid" 2>/dev/null; then
            kill "$old_pid" 2>/dev/null || true
            sleep 2
        fi
        rm -f "$pid_file"
    fi
    
    # Start service
    cd "$dir"
    if [[ "$command" == *"uvicorn"* ]] || [[ "$command" == *"python3"* ]]; then
        eval "source '$VENV_DIR/bin/activate' && $command" > "$log_file" 2>&1 &
    else
        eval "$command" > "$log_file" 2>&1 &
    fi
    local pid=$!
    echo "$pid" > "$pid_file"
    cd "$ARIA_ROOT"
    
    # Verify service started
    sleep 3
    if kill -0 "$pid" 2>/dev/null; then
        log_info "$name started (PID: $pid)"
    else
        log_error "Failed to start $name - check $log_file"
        return 1
    fi
}

start_services() {
    log_progress "Starting ARIA services with SSL..."
    
    # Activate Python environment
    source "$VENV_DIR/bin/activate"
    
    # Start Core Python services with SSL
    start_service "adaptive-engine" \
                 "uvicorn main:app --host 0.0.0.0 --port $ADAPTIVE_PORT --ssl-keyfile ../ssl-certs/aria-key.pem --ssl-certfile ../ssl-certs/aria-cert.pem --reload" \
                 "$ADAPTIVE_PORT" \
                 "adaptive-engine"
    
    start_service "speech-service" \
                 "uvicorn main:app --host 0.0.0.0 --port $SPEECH_PORT --ssl-keyfile ../ssl-certs/aria-key.pem --ssl-certfile ../ssl-certs/aria-cert.pem --reload" \
                 "$SPEECH_PORT" \
                 "speech-service"
    
    # Start AI Services with SSL
    log_progress "Starting AI Services..."
    
    start_service "ai-analytics" \
                 "python3 main.py" \
                 "$AI_ANALYTICS_PORT" \
                 "ai-services/analytics-service"
    
    start_service "mozilla-tts" \
                 "python3 main.py" \
                 "$MOZILLA_TTS_PORT" \
                 "ai-services/mozilla-tts-service"
    
    start_service "job-analyzer" \
                 "python3 main.py" \
                 "$JOB_ANALYZER_PORT" \
                 "ai-services/job-description-analyzer"
    
    start_service "ai-avatar" \
                 "python3 main.py" \
                 "$AI_AVATAR_PORT" \
                 "ai-services/ai-avatar-service"
    
    start_service "voice-synthesis" \
                 "python3 main.py" \
                 "$VOICE_SYNTHESIS_PORT" \
                 "ai-services/voice-synthesis-service"
    
    start_service "voice-isolation" \
                 "python3 main.py" \
                 "$VOICE_ISOLATION_PORT" \
                 "ai-services/voice-isolation-service"
    
    # Wait for all Python/AI services
    sleep 10
    
    # Start Java services with SSL
    start_service "user-management" \
                 "mvn spring-boot:run -Dspring-boot.run.profiles=dev-ssl-relaxed -Dserver.port=$USER_MGMT_PORT" \
                 "$USER_MGMT_PORT" \
                 "backend/user-management-service"
    
    start_service "interview-orchestrator" \
                 "java -jar target/interview-orchestrator-service-1.0.0-SNAPSHOT.jar --spring.profiles.active=dev-ssl-relaxed --server.port=$INTERVIEW_PORT" \
                 "$INTERVIEW_PORT" \
                 "backend/interview-orchestrator-service"
    
    # Wait for backend services
    sleep 10
    
    # Start Frontend with SSL
    start_service "frontend" \
                 "npm start -- --ssl --host localhost --port $FRONTEND_PORT" \
                 "$FRONTEND_PORT" \
                 "frontend"
    
    log_info "All services started"
}

check_health() {
    log_progress "Checking service health..."
    
    sleep 10
    
    # Check service health
    local services=(
        "adaptive-engine:$ADAPTIVE_PORT:/health"
        "speech-service:$SPEECH_PORT:/health"
        "interview-orchestrator:$INTERVIEW_PORT:/api/interview/health"
    )
    
    for service_info in "${services[@]}"; do
        IFS=':' read -ra ADDR <<< "$service_info"
        local name="${ADDR[0]}"
        local port="${ADDR[1]}"
        local endpoint="${ADDR[2]}"
        
        if curl -k -s --max-time 5 "https://localhost:$port$endpoint" > /dev/null 2>&1; then
            log_info "$name is healthy"
        else
            log_warn "$name is starting (may take a moment)"
        fi
    done
}

show_urls() {
    echo ""
    echo -e "${GREEN}🎉 ARIA Platform Started Successfully! 🎉${NC}"
    echo ""
    echo -e "${BLUE}🌐 Core Services (HTTPS/SSL Enabled):${NC}"
    echo "  🏠 Frontend Application:     https://localhost:$FRONTEND_PORT/"
    echo "  👥 User Management API:      https://localhost:$USER_MGMT_PORT/"
    echo "  🎯 Interview Orchestrator:   https://localhost:$INTERVIEW_PORT/api/interview"
    echo "  🤖 Adaptive Engine:          https://localhost:$ADAPTIVE_PORT/"
    echo "  🎤 Speech Service:           https://localhost:$SPEECH_PORT/"
    echo ""
    echo -e "${BLUE}🤖 AI Services:${NC}"
    echo "  📊 AI Analytics:             https://localhost:$AI_ANALYTICS_PORT/"
    echo "  🗣️  Mozilla TTS:              https://localhost:$MOZILLA_TTS_PORT/"
    echo "  📋 Job Description Analyzer: https://localhost:$JOB_ANALYZER_PORT/"
    echo "  🤖 AI Avatar:                https://localhost:$AI_AVATAR_PORT/"
    echo "  🔊 Voice Synthesis:          https://localhost:$VOICE_SYNTHESIS_PORT/"
    echo "  🎛️  Voice Isolation:          https://localhost:$VOICE_ISOLATION_PORT/"
    echo ""
    echo -e "${BLUE}📚 API Documentation:${NC}"
    echo "  📖 Adaptive Engine:          https://localhost:$ADAPTIVE_PORT/docs"
    echo "  📖 Speech Service:           https://localhost:$SPEECH_PORT/docs"
    echo "  📖 AI Analytics:             https://localhost:$AI_ANALYTICS_PORT/docs"
    echo "  📖 Mozilla TTS:              https://localhost:$MOZILLA_TTS_PORT/docs"
    echo "  📖 Job Analyzer:             https://localhost:$JOB_ANALYZER_PORT/docs"
    echo "  📖 AI Avatar:                https://localhost:$AI_AVATAR_PORT/docs"
    echo "  📖 Voice Synthesis:          https://localhost:$VOICE_SYNTHESIS_PORT/docs"
    echo "  📖 Voice Isolation:          https://localhost:$VOICE_ISOLATION_PORT/docs"
    echo ""
    echo -e "${BLUE}🔧 Management:${NC}"
    echo "  🛑 Stop services:            ./stop.sh"
    echo "  📋 View logs:                tail -f logs/[service-name].log"
    echo ""
    echo -e "${GREEN}✨ Ready for AI-powered interviews!${NC}"
    echo ""
}

# Main execution
main() {
    print_banner
    check_prerequisites
    setup_environment
    build_services
    start_redis
    start_services
    check_health
    show_urls
}

# Run main function
main "$@"
