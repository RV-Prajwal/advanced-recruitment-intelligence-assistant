#!/bin/bash

echo "🔍 ARIA Authentication & Session Debug Tool"
echo "==========================================="
echo ""

# Check if Chrome is running with SSL bypass
check_chrome_ssl() {
    echo "🌐 Chrome SSL Bypass Status:"
    if pgrep -f "chrome-ssl-bypass\|ssl-bypass\|ignore-certificate-errors" > /dev/null; then
        echo "  ✅ Chrome is running with SSL bypass flags"
    else
        echo "  ❌ Chrome is NOT running with SSL bypass flags"
        echo "  💡 Run: ./setup-ssl-trust.sh bypass"
    fi
    echo ""
}

# Test API endpoints
test_api_endpoints() {
    echo "🧪 Testing ARIA API Endpoints:"
    
    # Frontend
    echo -n "  Frontend (4200): "
    if curl -k -s --max-time 3 "https://localhost:4200" >/dev/null 2>&1; then
        echo "✅"
    else
        echo "❌"
    fi
    
    # Main API  
    echo -n "  Main API (8080): "
    if curl -k -s --max-time 3 "https://localhost:8080/health" >/dev/null 2>&1; then
        echo "✅"
    else
        if curl -k -s --max-time 3 "https://localhost:8080" >/dev/null 2>&1; then
            echo "✅ (no /health endpoint)"
        else
            echo "❌"
        fi
    fi
    
    # Session Service
    echo -n "  Session Service: "
    if curl -k -s --max-time 3 "https://localhost:8080/api/user/sessions/health" >/dev/null 2>&1; then
        echo "✅"
    else
        if curl -k -s --max-time 3 "https://localhost:8080/api/user/sessions" >/dev/null 2>&1; then
            echo "✅ (no /health endpoint)"
        else
            echo "❌"
        fi
    fi
    
    # Interview Service
    echo -n "  Interview Service: "
    if curl -k -s --max-time 3 "https://localhost:8081/api/interview/health" >/dev/null 2>&1; then
        echo "✅"
    else
        if curl -k -s --max-time 3 "https://localhost:8081/api/interview" >/dev/null 2>&1; then
            echo "✅ (no /health endpoint)"
        else
            echo "❌"
        fi
    fi
    
    echo ""
}

# Test authentication endpoints
test_auth_endpoints() {
    echo "🔐 Testing Authentication Endpoints:"
    
    # Test login endpoint
    echo -n "  Login endpoint: "
    login_response=$(curl -k -s --max-time 5 -w "%{http_code}" \
        -H "Content-Type: application/json" \
        -d '{"userId":"test","userType":"recruiter"}' \
        "https://localhost:8080/api/user/sessions/login" \
        -o /tmp/login_test.json 2>/dev/null)
    
    if [[ $login_response =~ ^2[0-9][0-9]$ ]] || [[ $login_response =~ ^4[0-9][0-9]$ ]]; then
        echo "✅ (responds with $login_response)"
        if [ -f /tmp/login_test.json ]; then
            echo "    Response preview:" $(head -c 100 /tmp/login_test.json)
            rm -f /tmp/login_test.json
        fi
    else
        echo "❌ (HTTP $login_response or no response)"
    fi
    
    echo ""
}

# Check browser local storage simulation
check_browser_storage() {
    echo "💾 Browser Storage Information:"
    echo "  Since this is a terminal script, we cannot access browser localStorage directly."
    echo "  In the browser console, check these keys:"
    echo "    - localStorage.getItem('aria_session')"
    echo "    - localStorage.getItem('aria_interview_token')"
    echo "    - localStorage.getItem('auth_token')"
    echo ""
}

# Provide troubleshooting steps
provide_troubleshooting() {
    echo "🔧 Troubleshooting Steps:"
    echo ""
    echo "1. AUTHENTICATION ISSUE (recruiterId: null):"
    echo "   - The recruiter is not properly logged in"
    echo "   - Session service is not returning user information"
    echo "   - Check if you're logged in as a recruiter in the browser"
    echo ""
    echo "2. QUICK FIX:"
    echo "   - Open Chrome with SSL bypass: ./setup-ssl-trust.sh bypass"
    echo "   - Navigate to https://localhost:4200"
    echo "   - Click 'Login' and log in as a recruiter"
    echo "   - Try scheduling interview again"
    echo ""
    echo "3. SESSION DEBUG (run in browser console):"
    echo "   localStorage.getItem('aria_session')"
    echo "   fetch('/api/user/sessions/validate')"
    echo ""
    echo "4. ALTERNATIVE LOGIN:"
    echo "   - Try logging in with these credentials:"
    echo "     User ID: recruiter1"
    echo "     User Type: recruiter"
    echo ""
    echo "5. BACKEND DEBUG:"
    echo "   - Check backend logs for session validation errors"
    echo "   - Verify session service is running on port 8080"
    echo "   - Check if user management service is configured correctly"
}

# Show current working directory and files
show_environment() {
    echo "📁 Current Environment:"
    echo "  Working Directory: $(pwd)"
    echo "  ARIA Scripts Available:"
    if [ -f "setup-ssl-trust.sh" ]; then
        echo "    ✅ setup-ssl-trust.sh"
    else
        echo "    ❌ setup-ssl-trust.sh (missing)"
    fi
    
    if [ -f "candidate-interview-access.sh" ]; then
        echo "    ✅ candidate-interview-access.sh"
    else
        echo "    ❌ candidate-interview-access.sh (missing)"
    fi
    
    if [ -f "start.sh" ]; then
        echo "    ✅ start.sh"
    else
        echo "    ❌ start.sh (missing)"
    fi
    echo ""
}

# Main execution
main() {
    show_environment
    check_chrome_ssl
    test_api_endpoints
    test_auth_endpoints
    check_browser_storage
    provide_troubleshooting
    
    echo "💡 Next Steps:"
    echo "1. Run: ./setup-ssl-trust.sh bypass"
    echo "2. Open the Chrome window that appears"
    echo "3. Navigate to https://localhost:4200"
    echo "4. Log in as a recruiter"
    echo "5. Try scheduling interview again"
    echo ""
    echo "If issues persist, check the browser console for detailed error messages."
}

main "$@"
