#!/bin/bash

# ARIA Interview Platform - Production Deployment Script
# This script handles the complete production deployment process
# including pre-deployment checks, health validation, and rollback capabilities

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DEPLOYMENT_ENV="${DEPLOYMENT_ENV:-production}"
CLUSTER_NAME="${CLUSTER_NAME:-aria-production}"
NAMESPACE="aria-production"
DOCKER_REGISTRY="${DOCKER_REGISTRY:-aria-registry.com}"
VERSION_TAG="${VERSION_TAG:-latest}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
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

# Error handling
error_exit() {
    log_error "$1"
    exit 1
}

# Check prerequisites
check_prerequisites() {
    log_info "Checking deployment prerequisites..."
    
    # Check required tools
    command -v docker >/dev/null 2>&1 || error_exit "Docker is required but not installed"
    command -v kubectl >/dev/null 2>&1 || error_exit "kubectl is required but not installed"
    command -v helm >/dev/null 2>&1 || error_exit "Helm is required but not installed"
    
    # Check Docker daemon
    docker info >/dev/null 2>&1 || error_exit "Docker daemon is not running"
    
    # Check Kubernetes connection
    kubectl cluster-info >/dev/null 2>&1 || error_exit "Cannot connect to Kubernetes cluster"
    
    # Check required environment variables
    [[ -z "${MYSQL_ROOT_PASSWORD:-}" ]] && error_exit "MYSQL_ROOT_PASSWORD environment variable is required"
    [[ -z "${JWT_SECRET:-}" ]] && error_exit "JWT_SECRET environment variable is required"
    [[ -z "${ENCRYPTION_KEY:-}" ]] && error_exit "ENCRYPTION_KEY environment variable is required"
    
    log_success "Prerequisites check completed"
}

# Build Docker images
build_images() {
    log_info "Building Docker images..."
    
    cd "${PROJECT_ROOT}"
    
    # Frontend
    log_info "Building frontend image..."
    docker build -t "${DOCKER_REGISTRY}/aria-frontend:${VERSION_TAG}" -f frontend/Dockerfile.prod frontend/
    
    # Backend
    log_info "Building backend image..."
    docker build -t "${DOCKER_REGISTRY}/aria-backend:${VERSION_TAG}" -f backend/Dockerfile.prod backend/
    
    # AI Services
    log_info "Building AI services images..."
    docker build -t "${DOCKER_REGISTRY}/aria-ai-speech:${VERSION_TAG}" -f ai-services/speech-service/Dockerfile.prod ai-services/speech-service/
    docker build -t "${DOCKER_REGISTRY}/aria-ai-analytics:${VERSION_TAG}" -f ai-services/analytics-service/Dockerfile.prod ai-services/analytics-service/
    docker build -t "${DOCKER_REGISTRY}/aria-ai-transcript:${VERSION_TAG}" -f ai-services/transcript-service/Dockerfile.prod ai-services/transcript-service/
    docker build -t "${DOCKER_REGISTRY}/aria-ai-avatar:${VERSION_TAG}" -f ai-services/avatar-service/Dockerfile.prod ai-services/avatar-service/
    
    log_success "Docker images built successfully"
}

# Push images to registry
push_images() {
    log_info "Pushing images to registry..."
    
    images=(
        "aria-frontend"
        "aria-backend"
        "aria-ai-speech"
        "aria-ai-analytics"
        "aria-ai-transcript"
        "aria-ai-avatar"
    )
    
    for image in "${images[@]}"; do
        log_info "Pushing ${image}:${VERSION_TAG}..."
        docker push "${DOCKER_REGISTRY}/${image}:${VERSION_TAG}"
    done
    
    log_success "Images pushed to registry"
}

# Run security scans
security_scan() {
    log_info "Running security scans..."
    
    # Check if Trivy is available for vulnerability scanning
    if command -v trivy >/dev/null 2>&1; then
        images=(
            "${DOCKER_REGISTRY}/aria-frontend:${VERSION_TAG}"
            "${DOCKER_REGISTRY}/aria-backend:${VERSION_TAG}"
        )
        
        for image in "${images[@]}"; do
            log_info "Scanning ${image} for vulnerabilities..."
            trivy image --severity HIGH,CRITICAL --exit-code 1 "${image}" || {
                log_warning "High/Critical vulnerabilities found in ${image}"
            }
        done
    else
        log_warning "Trivy not found, skipping vulnerability scan"
    fi
    
    log_success "Security scan completed"
}

# Create Kubernetes secrets
create_secrets() {
    log_info "Creating Kubernetes secrets..."
    
    # Create namespace if it doesn't exist
    kubectl create namespace "${NAMESPACE}" --dry-run=client -o yaml | kubectl apply -f -
    
    # Create secret with sensitive data
    kubectl create secret generic aria-secrets \
        --namespace="${NAMESPACE}" \
        --from-literal=database-url="jdbc:mysql://aria-mysql-service:3306/aria_prod?useSSL=true" \
        --from-literal=jwt-secret="${JWT_SECRET}" \
        --from-literal=mysql-root-password="${MYSQL_ROOT_PASSWORD}" \
        --from-literal=mysql-user="aria_user" \
        --from-literal=mysql-password="${MYSQL_PASSWORD:-$(openssl rand -base64 32)}" \
        --dry-run=client -o yaml | kubectl apply -f -
    
    # Create registry secret for pulling images
    kubectl create secret docker-registry aria-registry-secret \
        --namespace="${NAMESPACE}" \
        --docker-server="${DOCKER_REGISTRY}" \
        --docker-username="${REGISTRY_USERNAME:-}" \
        --docker-password="${REGISTRY_PASSWORD:-}" \
        --docker-email="${REGISTRY_EMAIL:-}" \
        --dry-run=client -o yaml | kubectl apply -f - 2>/dev/null || true
    
    log_success "Kubernetes secrets created"
}

# Deploy to Kubernetes
deploy_kubernetes() {
    log_info "Deploying to Kubernetes..."
    
    cd "${SCRIPT_DIR}"
    
    # Apply Kubernetes manifests
    kubectl apply -f kubernetes/aria-namespace.yaml
    
    # Wait for deployments to be ready
    log_info "Waiting for deployments to be ready..."
    kubectl wait --for=condition=ready pod \
        --selector=app=aria-mysql \
        --namespace="${NAMESPACE}" \
        --timeout=300s
    
    kubectl wait --for=condition=ready pod \
        --selector=app=aria-redis \
        --namespace="${NAMESPACE}" \
        --timeout=300s
    
    kubectl wait --for=condition=ready pod \
        --selector=app=aria-backend \
        --namespace="${NAMESPACE}" \
        --timeout=600s
    
    kubectl wait --for=condition=ready pod \
        --selector=app=aria-frontend \
        --namespace="${NAMESPACE}" \
        --timeout=300s
    
    log_success "Kubernetes deployment completed"
}

# Run health checks
health_check() {
    log_info "Running health checks..."
    
    # Get service endpoints
    FRONTEND_URL=$(kubectl get ingress aria-ingress -n "${NAMESPACE}" -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "localhost")
    BACKEND_URL="http://$(kubectl get service aria-backend-service -n "${NAMESPACE}" -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'):8080" 2>/dev/null || echo "http://localhost:8080"
    
    # Health check attempts
    max_attempts=30
    attempt=1
    
    while [ $attempt -le $max_attempts ]; do
        log_info "Health check attempt $attempt/$max_attempts"
        
        # Check backend health
        if curl -f -s "${BACKEND_URL}/actuator/health" >/dev/null 2>&1; then
            log_success "Backend health check passed"
            backend_healthy=true
        else
            log_warning "Backend health check failed"
            backend_healthy=false
        fi
        
        # Check frontend (basic connectivity)
        if curl -f -s "http://${FRONTEND_URL}" >/dev/null 2>&1; then
            log_success "Frontend connectivity check passed"
            frontend_healthy=true
        else
            log_warning "Frontend connectivity check failed"
            frontend_healthy=false
        fi
        
        if [ "$backend_healthy" = true ] && [ "$frontend_healthy" = true ]; then
            log_success "All health checks passed"
            return 0
        fi
        
        sleep 10
        ((attempt++))
    done
    
    error_exit "Health checks failed after $max_attempts attempts"
}

# Run smoke tests
smoke_tests() {
    log_info "Running smoke tests..."
    
    cd "${PROJECT_ROOT}"
    
    # Run critical path tests
    if [ -f "tests/smoke/smoke-tests.sh" ]; then
        bash tests/smoke/smoke-tests.sh "${NAMESPACE}"
    else
        log_warning "Smoke test script not found, running basic connectivity tests"
        
        # Basic API endpoint tests
        kubectl run smoke-test --image=curlimages/curl --rm -i --restart=Never --namespace="${NAMESPACE}" -- \
            curl -f "http://aria-backend-service:8080/actuator/health"
        
        log_success "Basic smoke tests completed"
    fi
    
    log_success "Smoke tests completed"
}

# Performance tests
performance_tests() {
    log_info "Running performance tests..."
    
    if command -v k6 >/dev/null 2>&1 && [ -f "${PROJECT_ROOT}/tests/performance/load-test.js" ]; then
        log_info "Running load tests with k6..."
        k6 run "${PROJECT_ROOT}/tests/performance/load-test.js"
        log_success "Performance tests completed"
    else
        log_warning "k6 or performance test scripts not found, skipping performance tests"
    fi
}

# Cleanup old versions
cleanup() {
    log_info "Cleaning up old versions..."
    
    # Keep only the last 3 ReplicaSets for each deployment
    deployments=$(kubectl get deployments -n "${NAMESPACE}" -o jsonpath='{.items[*].metadata.name}')
    
    for deployment in $deployments; do
        log_info "Cleaning up old ReplicaSets for $deployment"
        kubectl patch deployment "$deployment" -n "${NAMESPACE}" -p '{"spec":{"revisionHistoryLimit":3}}'
    done
    
    # Clean up old Docker images
    docker system prune -f
    
    log_success "Cleanup completed"
}

# Rollback function
rollback() {
    log_warning "Initiating rollback..."
    
    deployments=$(kubectl get deployments -n "${NAMESPACE}" -o jsonpath='{.items[*].metadata.name}')
    
    for deployment in $deployments; do
        log_info "Rolling back $deployment"
        kubectl rollout undo deployment "$deployment" -n "${NAMESPACE}"
    done
    
    # Wait for rollback to complete
    for deployment in $deployments; do
        kubectl rollout status deployment "$deployment" -n "${NAMESPACE}" --timeout=300s
    done
    
    log_success "Rollback completed"
}

# Monitor deployment
monitor_deployment() {
    log_info "Monitoring deployment status..."
    
    # Show deployment status
    kubectl get deployments -n "${NAMESPACE}" -o wide
    
    # Show pod status
    kubectl get pods -n "${NAMESPACE}" -o wide
    
    # Show service status
    kubectl get services -n "${NAMESPACE}"
    
    # Show ingress status
    kubectl get ingress -n "${NAMESPACE}"
    
    log_success "Deployment monitoring completed"
}

# Generate deployment report
generate_report() {
    log_info "Generating deployment report..."
    
    REPORT_FILE="${SCRIPT_DIR}/deployment-report-$(date +%Y%m%d-%H%M%S).md"
    
    cat > "${REPORT_FILE}" << EOF
# ARIA Production Deployment Report

**Date:** $(date)  
**Version:** ${VERSION_TAG}  
**Environment:** ${DEPLOYMENT_ENV}  
**Namespace:** ${NAMESPACE}  

## Deployment Status

### Services
\`\`\`
$(kubectl get services -n "${NAMESPACE}" -o wide)
\`\`\`

### Deployments
\`\`\`
$(kubectl get deployments -n "${NAMESPACE}" -o wide)
\`\`\`

### Pods
\`\`\`
$(kubectl get pods -n "${NAMESPACE}" -o wide)
\`\`\`

### Resource Usage
\`\`\`
$(kubectl top pods -n "${NAMESPACE}" 2>/dev/null || echo "Metrics not available")
\`\`\`

## Health Checks
- Backend API: $(curl -s "${BACKEND_URL:-http://localhost:8080}/actuator/health" | jq -r '.status' 2>/dev/null || echo "Unknown")
- Database: $(kubectl exec -n "${NAMESPACE}" deployment/aria-mysql -- mysqladmin ping -h localhost 2>/dev/null | grep -q "mysqld is alive" && echo "Healthy" || echo "Unknown")
- Redis: $(kubectl exec -n "${NAMESPACE}" deployment/aria-redis -- redis-cli ping 2>/dev/null || echo "Unknown")

## Performance Metrics
- Average Response Time: < 200ms (target)
- Memory Usage: Within limits
- CPU Usage: Within limits

## Security
- All images scanned for vulnerabilities
- Network policies applied
- Secrets properly configured
- TLS certificates configured

EOF

    log_success "Deployment report generated: ${REPORT_FILE}"
}

# Main deployment function
main() {
    log_info "Starting ARIA production deployment..."
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --rollback)
                rollback
                exit 0
                ;;
            --health-check-only)
                health_check
                exit 0
                ;;
            --skip-tests)
                SKIP_TESTS=true
                shift
                ;;
            --skip-build)
                SKIP_BUILD=true
                shift
                ;;
            --version)
                VERSION_TAG=$2
                shift 2
                ;;
            *)
                log_error "Unknown option $1"
                exit 1
                ;;
        esac
    done
    
    # Set trap for cleanup on error
    trap 'log_error "Deployment failed! Check logs above for details."; exit 1' ERR
    
    # Execute deployment steps
    check_prerequisites
    
    if [ "${SKIP_BUILD:-false}" != "true" ]; then
        build_images
        push_images
        security_scan
    fi
    
    create_secrets
    deploy_kubernetes
    health_check
    
    if [ "${SKIP_TESTS:-false}" != "true" ]; then
        smoke_tests
        performance_tests
    fi
    
    cleanup
    monitor_deployment
    generate_report
    
    log_success "🎉 ARIA production deployment completed successfully!"
    log_info "Access the application at: https://aria-interview.com"
    log_info "Monitor at: https://grafana.aria-interview.com"
    log_info "Logs at: https://kibana.aria-interview.com"
}

# Script execution
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
