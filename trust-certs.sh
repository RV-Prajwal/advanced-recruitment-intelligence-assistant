#!/bin/bash

# ARIA SSL Certificate Trust Helper
# Helps setup browser trust for self-signed certificates

echo "🔐 ARIA SSL Certificate Trust Helper"
echo "===================================="
echo ""
echo "The ERR_CERT_AUTHORITY_INVALID error is expected with self-signed certificates."
echo "Here's how to fix it:"
echo ""

echo "📋 Manual Browser Setup (Recommended):"
echo "1. Open each URL below in your browser"
echo "2. Click 'Advanced' when you see the security warning"
echo "3. Click 'Proceed to localhost (unsafe)' or 'Accept Risk'"
echo "4. For permanent trust: Click the 🔒 icon → Certificate → Trust"
echo ""

echo "🌐 ARIA Service URLs to Trust:"
echo "  • Frontend:              https://localhost:4200/"
echo "  • Adaptive Engine:       https://localhost:8001/health"
echo "  • Speech Service:        https://localhost:8002/health"  
echo "  • User Management:       https://localhost:8080/"
echo "  • Interview Orchestrator: https://localhost:8081/api/interview/health"
echo "  • AI Analytics:          https://localhost:8003/"
echo "  • AI Avatar:             https://localhost:8006/"
echo "  • Voice Isolation:       https://localhost:8008/"
echo ""

echo "⚡ Quick SSL Test:"
echo "Testing SSL connections..."
echo ""

services=(
    "adaptive-engine:8001:/health"
    "speech-service:8002:/health"
    "user-management:8080:/"
    "interview-orchestrator:8081:/api/interview/health"
    "frontend:4200:/"
)

for service_info in "${services[@]}"; do
    IFS=':' read -ra ADDR <<< "$service_info"
    name="${ADDR[0]}"
    port="${ADDR[1]}"
    endpoint="${ADDR[2]}"
    
    echo -n "  $name (port $port): "
    if curl -k -s --max-time 3 "https://localhost:$port$endpoint" > /dev/null 2>&1; then
        echo "✅ SSL Working"
    else
        echo "❌ Connection Failed"
    fi
done

echo ""
echo "🔧 Alternative Solutions:"
echo ""
echo "Option 1: Disable SSL (for development only)"
echo "  - Edit start.sh to remove --ssl flags"
echo "  - Use http:// URLs instead of https://"
echo ""
echo "Option 2: Use Chrome with disabled security (NOT RECOMMENDED)"
echo "  - Launch: /Applications/Google\\ Chrome.app/Contents/MacOS/Google\\ Chrome --ignore-certificate-errors --disable-web-security --user-data-dir=/tmp/chrome_dev"
echo ""
echo "Option 3: Install certificates in system keychain (macOS)"
echo "  - Open Keychain Access"
echo "  - Import ssl-certs/aria-cert.pem"
echo "  - Set to 'Always Trust'"
echo ""

echo "💡 Recommended: Just accept the certificates manually in your browser."
echo "This is standard for development environments with self-signed certificates."
echo ""
