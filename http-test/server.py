from http.server import BaseHTTPRequestHandler, HTTPServer
import logging

class RequestHandler(BaseHTTPRequestHandler):
    def format_html(self):
        html = ['<html><body><h2>Headers</h2><table><tr><th>Key</th><th>Value</th></tr>']
        for key, value in self.headers.items():
            html.append(f'<tr><td>{key}</td><td>{value}</td></tr>')
        html.append('</table></body></html>')
        return '\n'.join(html)

    def do_GET(self):
        path = self.path
        headers = [(key, value) for key, value in self.headers.items()]
        logging.info(f'GET request {path=} {headers=}')
        self.send_response(200)
        self.send_header('Content-Type', 'text/html')
        self.end_headers()
        self.wfile.write(self.format_html().encode('utf-8'))

    def do_POST(self):
        path = self.path
        headers = [header for header in self.headers]
        logging.info(f'POST request {path=} {headers=}')
        self.send_response(200)
        self.send_header('Content-Type', 'text/plain')
        self.end_headers()

logging.basicConfig(level=logging.INFO)
server = HTTPServer(('0.0.0.0', 8082), RequestHandler)
try:
    server.serve_forever()
except:
    pass
server.server_close()

