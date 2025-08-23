#!/usr/bin/env python3
"""
Simple test service to verify connectivity on port 8080
This simulates the user management service endpoints
"""

from http.server import HTTPServer, BaseHTTPRequestHandler
import json
import threading

class TestHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/api/user/sessions/validate':
            self.send_response(200)
            self.send_header('Content-type', 'application/json')
            self.send_header('Access-Control-Allow-Origin', '*')
            self.end_headers()
            response = {
                'status': 'success',
                'message': 'Test service is running',
                'service': 'user-management-test',
                'port': 8080
            }
            self.wfile.write(json.dumps(response).encode())
        elif self.path == '/health':
            self.send_response(200)
            self.send_header('Content-type', 'application/json')
            self.end_headers()
            response = {'status': 'UP', 'service': 'test-user-management'}
            self.wfile.write(json.dumps(response).encode())
        else:
            self.send_response(404)
            self.end_headers()
            self.wfile.write(b'Not Found')
    
    def do_OPTIONS(self):
        self.send_response(200)
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type, Authorization')
        self.end_headers()
    
    def log_message(self, format, *args):
        print(f"[TEST SERVICE] {format % args}")

if __name__ == '__main__':
    server = HTTPServer(('localhost', 8080), TestHandler)
    print(f"🚀 Test User Management Service starting on http://localhost:8080")
    print(f"📍 Health check: http://localhost:8080/health")
    print(f"🔐 Session validate: http://localhost:8080/api/user/sessions/validate")
    print(f"Press Ctrl+C to stop")
    
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print(f"\n🛑 Test service stopped")
        server.server_close()
