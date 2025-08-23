#!/bin/bash

echo "🔐 Setting up SSL certificate trust for all ARIA services..."

# Define all ARIA SSL endpoints that candidates need to access
ARIA_ENDPOINTS=(
    "https://localhost:4200"           # Frontend
    "https://localhost:8080"           # Main API
    "https://localhost:8081"           # AI Orchestrator
    "https://localhost:8002"           # Speech Service
    "https://localhost:8003"           # Analytics Service
    "https://localhost:8004"           # Mozilla TTS (may be down)
    "https://localhost:8005"           # Job Analyzer (may be down)
    "https://localhost:8006"           # AI Avatar Service
    "https://localhost:8007"           # Voice Synthesis (may be down)
    "https://localhost:8008"           # Voice Isolation
)

# Function to launch Chrome with SSL bypass for testing
launch_chrome_with_ssl_bypass() {
    echo "🚀 Launching Chrome with SSL bypass flags for testing..."
    
    # Kill any existing Chrome processes
    pkill -f "Google Chrome" 2>/dev/null || true
    sleep 2
    
    # Launch Chrome with comprehensive SSL bypass flags
    /Applications/Google\ Chrome.app/Contents/MacOS/Google\ Chrome \
        --ignore-certificate-errors \
        --ignore-ssl-errors \
        --ignore-certificate-errors-spki-list \
        --ignore-ssl-errors-spki-list \
        --allow-running-insecure-content \
        --disable-web-security \
        --allow-insecure-localhost \
        --user-data-dir=/tmp/chrome-ssl-bypass \
        --new-window \
        "https://localhost:4200" &
    
    echo "✅ Chrome launched with SSL bypass. Use this window for candidate testing."
    echo "📧 Candidate should use the interview link in THIS Chrome window."
    
    return 0
}

# Function to setup certificate trust in macOS Keychain (permanent solution)
setup_permanent_ssl_trust() {
    echo "🔑 Setting up permanent SSL certificate trust in macOS Keychain..."
    
    # Create temporary directory for certificates
    mkdir -p /tmp/aria-certs
    
    for endpoint in "${ARIA_ENDPOINTS[@]}"; do
        # Extract host and port
        host=$(echo $endpoint | sed 's|https://||' | sed 's|:[0-9]*||')
        port=$(echo $endpoint | sed 's|https://[^:]*:||' | sed 's|https://[^:]*|443|')
        
        if [[ "$host" == "localhost" ]]; then
            cert_file="/tmp/aria-certs/${port}.pem"
            
            echo "📥 Downloading certificate for ${endpoint}..."
            
            # Download the certificate
            echo -n | openssl s_client -connect localhost:${port} -servername localhost 2>/dev/null | \
                sed -ne '/-BEGIN CERTIFICATE-/,/-END CERTIFICATE-/p' > "$cert_file" 2>/dev/null
            
            if [[ -s "$cert_file" ]]; then
                echo "🔐 Adding certificate for port ${port} to Keychain..."
                
                # Add to keychain with trust settings
                sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain "$cert_file" 2>/dev/null || {
                    # Fallback to user keychain
                    security add-trusted-cert -d -r trustRoot -k ~/Library/Keychains/login.keychain "$cert_file" 2>/dev/null || {
                        echo "⚠️  Could not add cert for port ${port} to keychain (service may be down)"
                    }
                }
            else
                echo "⚠️  Could not download certificate for port ${port} (service may be down)"
            fi
        fi
    done
    
    # Cleanup
    rm -rf /tmp/aria-certs
    
    echo "✅ Permanent SSL trust setup completed."
    echo "🔄 You may need to restart your browser for changes to take effect."
}

# Function to create candidate access instructions
create_candidate_instructions() {
    cat > /tmp/aria-candidate-instructions.txt << 'EOF'
📋 ARIA CANDIDATE ACCESS INSTRUCTIONS
=====================================

🎯 FOR CANDIDATES JOINING INTERVIEWS:

OPTION 1: Use SSL Bypass Chrome (Easiest)
-----------------------------------------
1. Recruiter should run: ./setup-ssl-trust.sh bypass
2. This opens a special Chrome window that ignores SSL errors
3. Candidate clicks interview link in THIS Chrome window
4. Interview should load without SSL errors

OPTION 2: Manual Certificate Acceptance
---------------------------------------
1. Before joining interview, visit each URL and accept certificates:
   - https://localhost:4200 (click Advanced → Proceed)
   - https://localhost:8080 (click Advanced → Proceed)  
   - https://localhost:8081 (click Advanced → Proceed)
   - https://localhost:8002 (click Advanced → Proceed)
   - https://localhost:8003 (click Advanced → Proceed)
   - https://localhost:8008 (click Advanced → Proceed)

2. After accepting all certificates, use interview link normally

OPTION 3: Permanent Certificate Trust (Advanced)
-----------------------------------------------
1. Run: ./setup-ssl-trust.sh permanent
2. This installs certificates in macOS Keychain
3. Restart browser after setup
4. All ARIA services will be trusted permanently

🚨 TROUBLESHOOTING:
- If interview room shows "Connecting..." forever, it's likely SSL issues
- Try the SSL bypass Chrome option first
- Check browser console for certificate errors
- Contact recruiter if still having issues

EOF

    echo "📋 Candidate instructions saved to: /tmp/aria-candidate-instructions.txt"
    cat /tmp/aria-candidate-instructions.txt
}

# Main script logic
case "${1:-help}" in
    "bypass"|"chrome")
        launch_chrome_with_ssl_bypass
        ;;
    "permanent"|"keychain")
        setup_permanent_ssl_trust
        ;;
    "instructions"|"help")
        create_candidate_instructions
        ;;
    "test")
        echo "🧪 Testing SSL access to all ARIA endpoints..."
        for endpoint in "${ARIA_ENDPOINTS[@]}"; do
            echo "Testing $endpoint..."
            curl -k -s --max-time 5 "$endpoint" >/dev/null 2>&1
            if [[ $? -eq 0 ]]; then
                echo "  ✅ $endpoint is accessible"
            else
                echo "  ❌ $endpoint is not accessible (may be down)"
            fi
        done
        ;;
    *)
        echo "🔐 ARIA SSL Certificate Trust Setup"
        echo "Usage: $0 [option]"
        echo ""
        echo "Options:"
        echo "  bypass     - Launch Chrome with SSL bypass flags (recommended for testing)"
        echo "  permanent  - Install SSL certificates in macOS Keychain permanently"
        echo "  test       - Test accessibility of all ARIA SSL endpoints"
        echo "  help       - Show candidate access instructions"
        echo ""
        echo "Examples:"
        echo "  $0 bypass      # Quick solution for candidate testing"
        echo "  $0 permanent   # Permanent solution for development"
        echo "  $0 test        # Check which services are running"
        ;;
esac
