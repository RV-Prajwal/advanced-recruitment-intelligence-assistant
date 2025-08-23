#!/usr/bin/env python3
"""
Simple test service to verify connectivity on port 8081
This simulates the interview orchestrator service endpoints
"""

from http.server import HTTPServer, BaseHTTPRequestHandler
import json

class TestHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/health':
            self.send_response(200)
            self.send_header('Content-type', 'application/json')
            self.send_header('Access-Control-Allow-Origin', '*')
            self.end_headers()
            response = {'status': 'UP', 'service': 'test-interview-orchestrator'}
            self.wfile.write(json.dumps(response).encode())
        elif self.path.startswith('/api/'):
            self.send_response(200)
            self.send_header('Content-type', 'application/json')
            self.send_header('Access-Control-Allow-Origin', '*')
            self.end_headers()
            response = {
                'status': 'success',
                'message': 'Test orchestrator service is running',
                'service': 'interview-orchestrator-test',
                'port': 8081
            }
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
        print(f"[ORCHESTRATOR TEST] {format % args}")

if __name__ == '__main__':
    server = HTTPServer(('localhost', 8081), TestHandler)
    print(f"🚀 Test Interview Orchestrator Service starting on http://localhost:8081")
    print(f"📍 Health check: http://localhost:8081/health")
    print(f"Press Ctrl+C to stop")
    
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print(f"\n🛑 Test orchestrator service stopped")
        server.server_close()
