#!/bin/bash

# ARIA Platform - Stop Script
# Gracefully stops all ARIA services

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

print_banner() {
    echo ""
    echo -e "${RED}================================================================${NC}"
    echo -e "${RED}                                                                ${NC}"
    echo -e "${RED}     █████╗ ██████╗ ██╗ █████╗     ███████╗████████╗ ██████╗ ██████╗      ${NC}"
    echo -e "${RED}    ██╔══██╗██╔══██╗██║██╔══██╗    ██╔════╝╚══██╔══╝██╔═══██╗██╔══██╗     ${NC}"
    echo -e "${RED}    ███████║██████╔╝██║███████║    ███████╗   ██║   ██║   ██║██████╔╝     ${NC}"
    echo -e "${RED}    ██╔══██║██╔══██╗██║██╔══██║    ╚════██║   ██║   ██║   ██║██╔═══╝      ${NC}"
    echo -e "${RED}    ██║  ██║██║  ██║██║██║  ██║    ███████║   ██║   ╚██████╔╝██║          ${NC}"
    echo -e "${RED}    ╚═╝  ╚═╝╚═╝  ╚═╝╚═╝╚═╝  ╚═╝    ╚══════╝   ╚═╝    ╚═════╝ ╚═╝          ${NC}"
    echo -e "${RED}                                                                ${NC}"
    echo -e "${RED}                   Stopping All ARIA Services                  ${NC}"
    echo -e "${RED}                                                                ${NC}"
    echo -e "${RED}================================================================${NC}"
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
    echo -e "${BLUE}🛑 $1${NC}"
}

stop_service() {
    local name="$1"
    local pid_file="$PID_DIR/${name}.pid"
    
    if [ -f "$pid_file" ]; then
        local pid=$(cat "$pid_file")
        if kill -0 "$pid" 2>/dev/null; then
            log_progress "Stopping $name (PID: $pid)..."
            
            # Try graceful shutdown first
            kill "$pid" 2>/dev/null || true
            
            # Wait up to 10 seconds for graceful shutdown
            local count=0
            while [ $count -lt 10 ]; do
                if ! kill -0 "$pid" 2>/dev/null; then
                    break
                fi
                sleep 1
                ((count++))
            done
            
            # Force kill if still running
            if kill -0 "$pid" 2>/dev/null; then
                log_warn "Force stopping $name..."
                kill -9 "$pid" 2>/dev/null || true
                sleep 1
            fi
            
            # Verify stopped
            if ! kill -0 "$pid" 2>/dev/null; then
                log_info "$name stopped successfully"
            else
                log_error "Failed to stop $name"
                return 1
            fi
        else
            log_warn "$name was not running"
        fi
        
        # Remove PID file
        rm -f "$pid_file"
    else
        log_warn "No PID file found for $name"
    fi
}

stop_redis() {
    log_progress "Stopping Redis server..."
    
    local redis_pids=$(pgrep -f "redis-server" 2>/dev/null || true)
    if [ -n "$redis_pids" ]; then
        echo "$redis_pids" | while read -r pid; do
            if kill -0 "$pid" 2>/dev/null; then
                kill "$pid" 2>/dev/null || true
                sleep 1
                if ! kill -0 "$pid" 2>/dev/null; then
                    log_info "Redis server stopped (PID: $pid)"
                else
                    kill -9 "$pid" 2>/dev/null || true
                    log_info "Redis server force stopped (PID: $pid)"
                fi
            fi
        done
    else
        log_info "Redis server was not running"
    fi
}

stop_port_processes() {
    log_progress "Checking for processes on ARIA ports..."
    
    local ports=(4200 8080 8081 8001 8002 8003 8004 8005 8006 8007 8008 6379)
    
    for port in "${ports[@]}"; do
        local pids=$(lsof -ti :$port 2>/dev/null || true)
        if [ -n "$pids" ]; then
            echo "$pids" | while read -r pid; do
                if kill -0 "$pid" 2>/dev/null; then
                    local process_name=$(ps -p "$pid" -o comm= 2>/dev/null || echo "unknown")
                    log_progress "Stopping process $process_name on port $port (PID: $pid)"
                    kill "$pid" 2>/dev/null || true
                    sleep 1
                    if kill -0 "$pid" 2>/dev/null; then
                        kill -9 "$pid" 2>/dev/null || true
                    fi
                fi
            done
        fi
    done
}

archive_logs() {
    if [ -d "$LOGS_DIR" ] && [ "$(ls -A $LOGS_DIR 2>/dev/null)" ]; then
        local archive_name="archive_$(date +%Y%m%d_%H%M%S)"
        local archive_path="$LOGS_DIR/$archive_name"
        
        log_progress "Archiving logs to $archive_name..."
        
        mkdir -p "$archive_path"
        
        # Move log files (but keep directories and redis log)
        for log_file in "$LOGS_DIR"/*.log; do
            if [ -f "$log_file" ] && [ "$(basename "$log_file")" != "redis-server.log" ]; then
                mv "$log_file" "$archive_path/"
            fi
        done
        
        log_info "Logs archived to $archive_path"
    fi
}

cleanup() {
    log_progress "Cleaning up..."
    
    # Remove all PID files
    if [ -d "$PID_DIR" ]; then
        rm -f "$PID_DIR"/*.pid
        log_info "PID files cleaned up"
    fi
    
    # Archive logs
    archive_logs
}

verify_stopped() {
    log_progress "Verifying all services stopped..."
    
    local ports=(4200 8080 8081 8001 8002)
    local running_services=()
    
    for port in "${ports[@]}"; do
        if lsof -i :$port >/dev/null 2>&1; then
            running_services+=("port $port")
        fi
    done
    
    if [ ${#running_services[@]} -eq 0 ]; then
        log_info "All ARIA services stopped successfully"
        return 0
    else
        log_error "Some services still running: ${running_services[*]}"
        return 1
    fi
}

show_summary() {
    echo ""
    echo -e "${GREEN}🎉 ARIA Platform Stopped Successfully! 🎉${NC}"
    echo ""
    echo -e "${BLUE}📋 Summary:${NC}"
    echo "  🛑 All ARIA services stopped"
    echo "  🧹 PID files cleaned up"
    echo "  📦 Logs archived"
    echo "  🔓 Ports freed: 4200, 8080, 8081, 8001, 8002"
    echo ""
    echo -e "${BLUE}🚀 To restart ARIA:${NC}"
    echo "  ./start.sh"
    echo ""
    echo -e "${GREEN}✨ System is clean and ready!${NC}"
    echo ""
}

force_stop() {
    log_progress "Force stopping all ARIA services..."
    
    # Kill all processes by name patterns
    local process_patterns=(
        "uvicorn.*main:app"
        "java.*user-management-service"
        "java.*interview-orchestrator-service"
        "node.*ng.*serve"
        "npm.*start"
        "mvn.*spring-boot:run"
    )
    
    for pattern in "${process_patterns[@]}"; do
        local pids=$(pgrep -f "$pattern" 2>/dev/null || true)
        if [ -n "$pids" ]; then
            echo "$pids" | while read -r pid; do
                kill -9 "$pid" 2>/dev/null || true
                log_info "Force killed process (PID: $pid)"
            done
        fi
    done
    
    # Stop port processes
    stop_port_processes
}

# Main execution
main() {
    print_banner
    
    # Check for force flag
    if [ "$1" = "force" ] || [ "$1" = "-f" ] || [ "$1" = "--force" ]; then
        force_stop
    else
        # Graceful shutdown
        log_progress "Gracefully stopping ARIA services..."
        
        # Stop services in reverse order
        stop_service "frontend"
        stop_service "interview-orchestrator" 
        stop_service "user-management"
        
        # Stop AI services
        stop_service "voice-isolation"
        stop_service "voice-synthesis"
        stop_service "ai-avatar"
        stop_service "job-analyzer"
        stop_service "mozilla-tts"
        stop_service "ai-analytics"
        
        # Stop core Python services
        stop_service "speech-service"
        stop_service "adaptive-engine"
        
        # Stop Redis
        stop_redis
        
        # Check for any remaining processes on our ports
        stop_port_processes
    fi
    
    # Cleanup
    cleanup
    
    # Verify all stopped
    if verify_stopped; then
        show_summary
    else
        echo ""
        log_error "Some services may still be running"
        echo -e "${YELLOW}Try force stop: ./stop.sh force${NC}"
        echo ""
        exit 1
    fi
}

# Help message
if [ "$1" = "help" ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
    echo "ARIA Platform Stop Script"
    echo ""
    echo "Usage: ./stop.sh [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  (no options)    Graceful shutdown of all services"
    echo "  force, -f       Force stop all services immediately"
    echo "  help, -h        Show this help message"
    echo ""
    echo "Examples:"
    echo "  ./stop.sh       # Graceful shutdown"
    echo "  ./stop.sh force # Force stop all services"
    echo ""
    exit 0
fi

# Run main function
main "$@"
