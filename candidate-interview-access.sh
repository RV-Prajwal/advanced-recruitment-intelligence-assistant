#!/bin/bash

# ARIA Candidate Interview Access Script
# This script helps candidates join interviews despite SSL certificate issues

echo "👋 Welcome to ARIA Interview Platform!"
echo "🎯 This script will help you access your interview despite SSL certificate issues."
echo ""

# Function to detect if Chrome is installed
detect_chrome() {
    if [[ -f "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" ]]; then
        return 0
    else
        return 1
    fi
}

# Function to launch Chrome with SSL bypass
launch_interview_browser() {
    local interview_url="$1"
    
    if [[ -z "$interview_url" ]]; then
        echo "❌ No interview URL provided."
        echo "📧 Please use the interview link provided in your email."
        exit 1
    fi
    
    echo "🚀 Launching secure browser session for your interview..."
    
    # Kill any existing Chrome processes to ensure clean start
    pkill -f "Google Chrome" 2>/dev/null || true
    sleep 2
    
    # Create unique user data directory for this interview session
    INTERVIEW_SESSION_DIR="/tmp/aria-interview-$(date +%s)"
    
    # Launch Chrome with SSL bypass flags specifically for ARIA interview
    /Applications/Google\ Chrome.app/Contents/MacOS/Google\ Chrome \
        --ignore-certificate-errors \
        --ignore-ssl-errors \
        --ignore-certificate-errors-spki-list \
        --ignore-ssl-errors-spki-list \
        --allow-running-insecure-content \
        --disable-web-security \
        --allow-insecure-localhost \
        --disable-extensions \
        --user-data-dir="$INTERVIEW_SESSION_DIR" \
        --new-window \
        --window-size=1200,800 \
        --start-maximized \
        "$interview_url" &
    
    echo "✅ Interview browser launched successfully!"
    echo "📱 Your interview should now load in the browser window."
    echo "🔒 This browser session bypasses SSL certificate issues."
    echo ""
    echo "💡 Tips for your interview:"
    echo "   - Make sure your camera and microphone are working"
    echo "   - Use this browser window for the entire interview"
    echo "   - Don't close this terminal until interview is complete"
    echo ""
    
    # Wait for user confirmation before cleanup
    echo "Press Enter when your interview is complete to cleanup..."
    read
    
    # Cleanup
    echo "🧹 Cleaning up interview session..."
    pkill -f "chrome-ssl-bypass" 2>/dev/null || true
    rm -rf "$INTERVIEW_SESSION_DIR" 2>/dev/null || true
    echo "✅ Cleanup complete."
}

# Function to show manual workaround
show_manual_workaround() {
    echo "🔧 MANUAL WORKAROUND for SSL Issues:"
    echo "=================================="
    echo ""
    echo "If the automatic browser launch doesn't work, try this:"
    echo ""
    echo "1. Open Google Chrome manually"
    echo ""
    echo "2. Visit these URLs and accept the security warnings:"
    echo "   📍 https://localhost:4200 (Main ARIA site)"
    echo "   📍 https://localhost:8080 (API server)"
    echo "   📍 https://localhost:8081 (AI services)"
    echo "   📍 https://localhost:8002 (Speech processing)"
    echo "   📍 https://localhost:8003 (Analytics)"
    echo ""
    echo "3. For each URL:"
    echo "   - Click 'Advanced' when you see the security warning"
    echo "   - Click 'Proceed to localhost (unsafe)'"
    echo "   - Wait for the page to load"
    echo ""
    echo "4. After accepting all certificates, use your interview link normally"
    echo ""
    echo "🆘 If you still can't access the interview, contact your recruiter."
}

# Function to validate interview URL
validate_interview_url() {
    local url="$1"
    
    if [[ -z "$url" ]]; then
        return 1
    fi
    
    # Check if it's a localhost ARIA interview URL
    if echo "$url" | grep -q "localhost.*interview"; then
        return 0
    fi
    
    # Check if it has interview-related parameters
    if echo "$url" | grep -qE "(sessionId|token|interview)"; then
        return 0
    fi
    
    return 1
}

# Main script logic
main() {
    # Check if interview URL was provided as argument
    INTERVIEW_URL="$1"
    
    # If no URL provided, ask user
    if [[ -z "$INTERVIEW_URL" ]]; then
        echo "📧 Please paste your interview link (from email):"
        read -r INTERVIEW_URL
    fi
    
    # Validate the URL
    if ! validate_interview_url "$INTERVIEW_URL"; then
        echo "⚠️  This doesn't look like an ARIA interview URL."
        echo "🔍 Expected format: https://localhost:4200/interview-room/SESSION_ID?token=..."
        echo ""
        echo "👀 Your URL: $INTERVIEW_URL"
        echo ""
        echo "Do you want to proceed anyway? (y/N):"
        read -r proceed
        if [[ ! "$proceed" =~ ^[Yy]$ ]]; then
            echo "❌ Cancelled. Please check your interview link."
            exit 1
        fi
    fi
    
    # Check if Chrome is installed
    if ! detect_chrome; then
        echo "❌ Google Chrome not found."
        echo "📥 Please install Google Chrome and try again."
        echo "🔗 Download from: https://www.google.com/chrome/"
        exit 1
    fi
    
    echo "✅ Interview URL validated: $INTERVIEW_URL"
    echo ""
    
    # Ask user for their preference
    echo "🔧 How would you like to access your interview?"
    echo "1) Automatic (recommended) - Launch special browser session"
    echo "2) Manual - Show SSL workaround instructions"
    echo ""
    echo "Enter your choice (1 or 2): "
    read -r choice
    
    case "$choice" in
        1|"")
            launch_interview_browser "$INTERVIEW_URL"
            ;;
        2)
            show_manual_workaround
            ;;
        *)
            echo "❌ Invalid choice. Defaulting to automatic launch..."
            launch_interview_browser "$INTERVIEW_URL"
            ;;
    esac
}

# Run main function with all arguments
main "$@"
