"""Fake walls for test/run.sh. /dd: DataDome wall for Chrome, real page for Firefox. /both: wall for everyone.
/cf: translated Cloudflare challenge that clears itself after 8s (title regexes miss it; the _cf_chl_opt marker does not)."""
import http.server

REAL = "<html><head><title>Real page</title></head><body><p>" + "REALCONTENT here. " * 200 + "</p></body></html>"
DD = "<html><head><title>x.test</title></head><body><iframe src='https://geo.captcha-delivery.com/captcha/'></iframe>x.test</body></html>"
CF = ("<!doctype html><html lang='id-id'><head><title>Tunggu sebentar...</title></head><body><script>window._cf_chl_opt={cType:'managed'};"
      "setTimeout(()=>location.replace('/real'),8000)</script><p>Melakukan verifikasi keamanan. " + "Situs web menggunakan layanan keamanan. " * 7 + "</p></body></html>")


class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        ff = "Firefox" in self.headers.get("User-Agent", "")
        b = {"/ok": REAL, "/real": REAL, "/dd": REAL if ff else DD, "/both": DD, "/cf": CF}.get(self.path, "")
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.end_headers(); self.wfile.write(b.encode())

    def log_message(self, *a):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", 8098), H).serve_forever()
