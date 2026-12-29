#!/usr/bin/env python3
"""Prints the next TestFlight build number: highest build already in App Store Connect for this bundle id + 1.
Prints 1 if the app or its builds do not exist yet. Needs ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8 (PEM or base64)."""
import base64, os, sys, time, subprocess
try:
    import jwt, requests
except ImportError:
    subprocess.run([sys.executable, "-m", "pip", "install", "--quiet", "--user", "--break-system-packages", "pyjwt", "cryptography", "requests"], check=False)
    import jwt, requests
bundle = sys.argv[1]
pem = os.environ["ASC_KEY_P8"]
if "BEGIN PRIVATE KEY" not in pem:
    pem = base64.b64decode(pem).decode()
now = int(time.time())
tok = jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                 pem, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})
h = {"Authorization": "Bearer " + tok}
B = "https://api.appstoreconnect.apple.com/v1"
try:
    r = requests.get(f"{B}/apps", headers=h, params={"filter[bundleId]": bundle}, timeout=60); r.raise_for_status()
    apps = r.json()["data"]
    best = 0
    if apps:
        url, params = f"{B}/builds", {"filter[app]": apps[0]["id"], "limit": 200}
        while url:
            r = requests.get(url, headers=h, params=params, timeout=60); r.raise_for_status(); j = r.json()
            for b in j["data"]:
                try: best = max(best, int(b["attributes"]["version"]))
                except (ValueError, KeyError): pass
            url, params = j.get("links", {}).get("next"), None
    print(best + 1)
except Exception as e:
    print(f"warning: could not read App Store Connect ({type(e).__name__}); falling back", file=sys.stderr)
    print(int(os.environ.get("BUILD_NUMBER", "1")) + 100)
