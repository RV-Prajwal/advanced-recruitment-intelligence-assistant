#!/bin/bash

# ARIA Platform Railway Deployment Script
# This script automates the deployment of ARIA to Railway

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if Railway CLI is installed
check_railway_cli() {
    log_info "Checking Railway CLI installation..."
    if ! command -v railway &> /dev/null; then
        log_error "Railway CLI is not installed."
        log_info "Install it from: https://docs.railway.app/develop/cli"
        log_info "Or run: npm install -g @railway/cli"
        exit 1
    fi
    log_success "Railway CLI is installed"
}

# Login to Railway
railway_login() {
    log_info "Checking Railway authentication..."
    if ! railway whoami &> /dev/null; then
        log_warning "Not logged in to Railway"
        log_info "Please login to Railway..."
        railway login
    fi
    log_success "Authenticated with Railway"
}

# Create or connect to Railway project
setup_project() {
    log_info "Setting up Railway project..."
    
    read -p "Do you want to create a new Railway project or connect to existing? (new/existing): " choice
    
    if [ "$choice" = "new" ]; then
        read -p "Enter project name (default: aria-platform): " project_name
        project_name=${project_name:-aria-platform}
        railway project new "$project_name"
        log_success "Created new project: $project_name"
    else
        log_info "Available projects:"
        railway project list
        read -p "Enter project ID or name to connect: " project_id
        railway project connect "$project_id"
        log_success "Connected to existing project"
    fi
}

# Deploy services to Railway
deploy_services() {
    log_info "Starting deployment of ARIA services..."
    
    # Services to deploy (Railway will handle them as separate services)
    services=(
        "frontend"
        "user-management" 
        "interview-orchestrator"
        "adaptive-engine"
        "speech-service"
        "ai-analytics"
        "mozilla-tts"
        "job-analyzer"
        "ai-avatar"
        "voice-synthesis"
        "voice-isolation"
    )
    
    log_info "Railway will auto-detect services from docker-compose.yml"
    log_info "Deploying the entire platform..."
    
    # Deploy using Railway's automatic service detection
    railway up --detach
    
    log_success "Deployment initiated for all services"
}

# Set up databases
setup_databases() {
    log_info "Setting up databases..."
    
    log_info "Adding MySQL database..."
    railway plugin add mysql || log_warning "MySQL plugin may already exist"
    
    log_info "Adding Redis database..."
    railway plugin add redis || log_warning "Redis plugin may already exist"
    
    log_success "Database plugins added"
}

# Configure environment variables
setup_environment() {
    log_info "Setting up environment variables..."
    
    # Set common environment variables
    railway variables set NODE_ENV=production
    railway variables set SPRING_PROFILES_ACTIVE=railway
    
    log_warning "Please manually configure the following environment variables in Railway dashboard:"
    log_info "1. JWT_SECRET - Your secure JWT secret"
    log_info "2. CORS_ALLOWED_ORIGINS - Your frontend URL"
    log_info "3. Any API keys (OpenAI, etc.) if needed"
    
    log_info "Opening Railway dashboard for environment configuration..."
    railway open
}

# Display deployment information
show_deployment_info() {
    log_success "🚀 ARIA Platform deployment initiated!"
    echo ""
    log_info "Next steps:"
    echo "1. Monitor deployment progress in Railway dashboard"
    echo "2. Configure environment variables"
    echo "3. Set up custom domains if needed"
    echo "4. Test your application endpoints"
    echo ""
    log_info "Useful commands:"
    echo "• railway status        - Check service status"
    echo "• railway logs          - View service logs"
    echo "• railway open          - Open project dashboard"
    echo "• railway domain        - Manage custom domains"
    echo ""
    log_success "Happy deploying! 🎉"
}

# Main execution
main() {
    log_info "🚀 Starting ARIA Platform Railway Deployment"
    echo "=============================================="
    
    check_railway_cli
    railway_login
    setup_project
    setup_databases
    deploy_services
    setup_environment
    show_deployment_info
}

# Run main function
main "$@"
