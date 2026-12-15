#!/usr/bin/env python3
"""Upload a new .iq version of an app to the Connect IQ Store.

Garmin has no public upload API. This script uses the same endpoints as the
developer dashboard (idea taken from NxT-Solutions/Traceway, MIT license).
It can break when Garmin changes the site. The account must sign in without
two-step verification.

Env: GARMIN_USERNAME, GARMIN_PASSWORD.
Usage: ciq_store.py --app-id UUID [--iq FILE --version X.Y.Z [--whats-new FILE]] [--screens DIR]
                    [--description FILE] [--title FILE] [--icon PNG] [--hero PNG] [--show]
"""
import argparse
import base64
import hashlib
import http.cookiejar
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
import uuid

API = "https://apps.garmin.com/api/ciq-developerservices"
SERVICE = "https://apps.garmin.com/api/auth/login?returnTo=%2Fen-US%2Fdeveloper%2Fdashboard"
SIGN_IN = ("https://sso.garmin.com/sso/signin?service=" + urllib.parse.quote(SERVICE, safe="")
           + "&clientId=APPS_LIBRARY&embedWidget=true")
UA = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36"


class StoreError(Exception):
    pass


class Store:
    def __init__(self):
        self.jar = http.cookiejar.CookieJar()
        self.opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.jar))

    def call(self, method, url, ok=(200,), data=None, headers=None):
        req = urllib.request.Request(url, data=data, method=method)
        req.add_header("User-Agent", UA)
        for k, v in (headers or {}).items():
            req.add_header(k, v)
        try:
            with self.opener.open(req, timeout=120) as resp:
                status, body = resp.status, resp.read()
        except urllib.error.HTTPError as e:
            status, body = e.code, e.read()
        if status not in ok:
            short = re.sub(r"/developers/[^/?]+", "/developers/…", url.split("?")[0])
            raise StoreError(f"{method} {short} -> HTTP {status}: {body[:300]!r}")
        return body

    def json_call(self, method, url, ok=(200,), data=None, headers=None):
        body = self.call(method, url, ok, data, {"Accept": "application/json", **(headers or {})})
        return json.loads(body) if body.strip() else {}

    def login(self, user, password):
        html = self.call("GET", SIGN_IN).decode("utf-8", "replace")
        fields = dict(re.findall(r'<input[^>]*name="([^"]+)"[^>]*value="([^"]*)"', html))
        fields.update(username=user, password=password, embed="true")
        html = self.call("POST", SIGN_IN, data=urllib.parse.urlencode(fields).encode(),
                         headers={"Content-Type": "application/x-www-form-urlencoded",
                                  "Origin": "https://sso.garmin.com"}).decode("utf-8", "replace")
        m = re.search(r"ticket=([A-Za-z0-9-]+)", html)
        if not m:
            st = re.search(r'var status\s*=\s*"([^"]*)"', html)
            raise StoreError("sign-in failed (status: %s). Check the user, the password, "
                             "and that two-step verification is off." % (st.group(1) if st else "unknown"))
        self.call("GET", SERVICE + "&ticket=" + m.group(1), ok=(200, 302))
        if not any("apps.garmin.com" in c.domain for c in self.jar):
            raise StoreError("sign-in gave no apps.garmin.com session")

    def developer_id(self, app_id):
        data = self.json_call("GET", f"{API}/developers")
        items = data if isinstance(data, list) else [data]
        ids = []
        for it in items:
            if isinstance(it, dict):
                ids += [str(it[k]) for k in ("id", "developerId", "userId", "garminGuid", "myGarminCustomerId") if it.get(k)]
            elif isinstance(it, str):
                ids.append(it)
        seen = {}
        for dev in ids:
            text = self.call("GET", f"{API}/developers/{dev}/apps?locale=en-US").decode("utf-8", "replace").lower()
            if app_id.lower() in text:
                return dev
            seen[len(seen)] = sorted(set(re.findall(r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}", text)))
        # Shapes and app ids only (CI logs may be public): no names, e-mails or developer ids.
        raise StoreError(f"app {app_id} not found under this account. /developers shape: "
                         f"{json.dumps(skeleton(data))}; developers found: {len(ids)}; app ids per developer: {seen}")


def multipart(parts):
    """parts: list of (name, filename or None, content type, bytes)."""
    b = uuid.uuid4().hex
    out = b""
    for name, fname, ctype, data in parts:
        disp = f'form-data; name="{name}"' + (f'; filename="{fname}"' if fname else "")
        out += (f"--{b}\r\nContent-Disposition: {disp}\r\nContent-Type: {ctype}\r\n\r\n").encode()
        out += data + b"\r\n"
    out += f"--{b}--\r\n".encode()
    return out, f"multipart/form-data; boundary={b}"


def set_whats_new(store, dev, app_id, version, temp_id, text):
    url = f"{API}/developers/{dev}/apps/{app_id}"
    meta = store.json_call("GET", f"{url}/metadata?isShadowApp=false")
    locs = meta.get("localizedAppModel") or []
    en = [m for m in locs if any(isinstance(v, str) and re.fullmatch(r"en([-_].*)?", v, re.I)
                                 for k, v in m.items() if "loc" in k.lower() or "lang" in k.lower())]
    for m in en or locs:
        m["appWhatsNew"] = text[:4000]
    meta["tempFileId"] = temp_id
    meta["externalAppVersion"] = version
    body, ctype = multipart([("appMetadata", "blob", "application/json", json.dumps(meta).encode())])
    store.json_call("PUT", url, ok=(200, 201, 204), data=body, headers={"Content-Type": ctype})


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--app-id", required=True, help="store app id (UUID from the dashboard URL)")
    ap.add_argument("--iq", help="new version to upload (needs --version)")
    ap.add_argument("--version")
    ap.add_argument("--whats-new")
    ap.add_argument("--screens", help="folder of PNGs that replace the store screenshots")
    ap.add_argument("--show", action="store_true", help="print the field names of the store listing (no values)")
    ap.add_argument("--description", help="text file that replaces the store description")
    ap.add_argument("--title", help="text file with the store title (max 50 characters), for every language")
    ap.add_argument("--icon", help="PNG (500x500, max 300 KB) that replaces the store icon")
    ap.add_argument("--hero", help="PNG (1440x720, max 2 MB) that replaces the hero image of every language")
    a = ap.parse_args()
    if not (a.iq or a.screens or a.show or a.description or a.title or a.icon or a.hero):
        sys.exit("::error::give --iq, --screens, --description, --title, --icon, --hero or --show")
    if a.iq and not re.fullmatch(r"\d+\.\d+\.\d+", a.version or ""):
        sys.exit("::error::--iq needs --version X.Y.Z")
    user, pw = os.environ.get("GARMIN_USERNAME"), os.environ.get("GARMIN_PASSWORD")
    if not user or not pw:
        sys.exit("::error::GARMIN_USERNAME and GARMIN_PASSWORD are needed")
    try:
        store = Store()
        store.login(user, pw)
        dev = store.developer_id(a.app_id)
        if a.show:
            meta = store.json_call("GET", f"{API}/developers/{dev}/apps/{a.app_id}/metadata?isShadowApp=false")
            print(json.dumps(skeleton(meta), indent=1))
        if a.iq:
            upload_version(store, dev, a)
        if a.description:   # before the screenshots, so a screenshot error does not block it
            with open(a.description, encoding="utf-8") as f:
                set_description(store, dev, a.app_id, f.read().strip())
        if a.title:
            with open(a.title, encoding="utf-8") as f:
                set_title(store, dev, a.app_id, f.read().strip())
        if a.icon or a.hero:
            set_images(store, dev, a.app_id, a.icon, a.hero)
        if a.screens:
            replace_screenshots(store, dev, a.app_id, a.screens)
    except (StoreError, ValueError, OSError) as e:
        sys.exit(f"::error::{e}")


def upload_version(store, dev, a):
    with open(a.iq, "rb") as f:
        body, ctype = multipart([("appBinaryFile", os.path.basename(a.iq),
                                  "application/octet-stream", f.read())])
    q = urllib.parse.urlencode({"isNewAppVersion": "true", "appVersion": a.version, "appId": a.app_id})
    res = store.json_call("POST", f"{API}/iqFiles/validate?{q}", data=body,
                          headers={"Content-Type": ctype})
    temp_id = res.get("tempFileId")
    if not temp_id:
        raise StoreError(f"validate gave no tempFileId: {str(res)[:300]}")
    store.json_call("POST", f"{API}/developers/{dev}/apps/{a.app_id}/version?locale=en-US&juniorAppUpdate=false",
                    ok=(200, 201, 204), data=json.dumps({"tempFileId": temp_id, "appVersion": a.version}).encode(),
                    headers={"Content-Type": "application/json"})
    print(f"uploaded {a.version}")
    if a.whats_new:
        try:
            with open(a.whats_new, encoding="utf-8") as f:
                set_whats_new(store, dev, a.app_id, a.version, temp_id, f.read().strip())
            print("what's new saved")
        except (StoreError, ValueError, OSError) as e:
            print(f"::warning::version uploaded, but what's new not saved: {e}")


def skeleton(v):
    """Shape of a JSON value without its data: keys, types, list sizes (CI logs may be public)."""
    if isinstance(v, dict):
        return {k: skeleton(x) for k, x in v.items()}
    if isinstance(v, list):
        return [f"{len(v)} items"] + ([skeleton(v[0])] if v else [])
    return type(v).__name__


def screenshot_ids(meta):
    """Ids of the store screenshots, from any list under a key with 'screenshot' in its name."""
    ids = []
    for k, v in meta.items():
        if "screenshot" in k.lower() and isinstance(v, list):
            for s in v:
                sid = s.get("id") or s.get("screenshotId") if isinstance(s, dict) else s
                if isinstance(sid, (str, int)) and str(sid) and "/" not in str(sid):   # ids, not URLs
                    ids.append(str(sid))
    return ids


def set_description(store, dev, app_id, text):
    """Replace appDescription in every language of the listing (Rally has one)."""
    url = f"{API}/developers/{dev}/apps/{app_id}"
    meta = store.json_call("GET", f"{url}/metadata?isShadowApp=false")
    locs = meta.get("localizedAppModel") or []
    if not locs:
        raise StoreError("listing has no localizedAppModel")
    for m in locs:
        m["appDescription"] = text
    body, ctype = multipart([("appMetadata", "blob", "application/json", json.dumps(meta).encode())])
    store.json_call("PUT", url, ok=(200, 201, 204), data=body, headers={"Content-Type": ctype})
    print(f"description saved ({len(text)} characters)")


TITLE_LIMIT = 50


def set_title(store, dev, app_id, title):
    """Replace appTitle in every language of the listing."""
    if not 1 <= len(title) <= TITLE_LIMIT:
        raise StoreError(f"the title must be 1 to {TITLE_LIMIT} characters, it is {len(title)}")
    url = f"{API}/developers/{dev}/apps/{app_id}"
    meta = store.json_call("GET", f"{url}/metadata?isShadowApp=false")
    locs = meta.get("localizedAppModel") or []
    if not locs:
        raise StoreError("listing has no localizedAppModel")
    if all(m.get("appTitle") == title for m in locs):
        print("title already up to date")
        return
    for m in locs:
        m["appTitle"] = title
    body, ctype = multipart([("appMetadata", "blob", "application/json", json.dumps(meta).encode())])
    store.json_call("PUT", url, ok=(200, 201, 204), data=body, headers={"Content-Type": ctype})
    print(f"title saved ({len(title)} characters)")


ICON_LIMIT, HERO_LIMIT = 300 * 1024, 2048 * 1024


def read_png(path, limit):
    with open(path, "rb") as f:
        data = f.read()
    if not data.startswith(b"\x89PNG"):
        raise StoreError(f"{path} is not a PNG")
    if len(data) > limit:
        raise StoreError(f"{path} is {len(data) // 1024} KB, the store takes at most {limit // 1024} KB")
    return data


def same_image(store, url, data):
    """True if the image the listing shows now has the same bytes (so nothing is sent)."""
    if not url or not isinstance(url, str) or url.startswith("data:"):
        return False
    try:
        return hashlib.sha256(store.call("GET", url)).digest() == hashlib.sha256(data).digest()
    except (StoreError, ValueError, OSError):
        return False


def set_images(store, dev, app_id, icon_path, hero_path):
    """Replace the store icon (multipart part iconFile) and the hero image
    (heroImageBase64Encoded in each language), in one PUT. Field names as in Traceway."""
    url = f"{API}/developers/{dev}/apps/{app_id}"
    meta = store.json_call("GET", f"{url}/metadata?isShadowApp=false")
    parts, changed = [], []
    if icon_path:
        icon = read_png(icon_path, ICON_LIMIT)
        if not same_image(store, meta.get("iconUrl"), icon):
            parts.append(("iconFile", os.path.basename(icon_path), "image/png", icon))
            changed.append("icon")
    if hero_path:
        hero = read_png(hero_path, HERO_LIMIT)
        locs = meta.get("localizedAppModel") or []
        if not locs:
            raise StoreError("listing has no localizedAppModel")
        encoded = base64.b64encode(hero).decode()
        for m in locs:
            if same_image(store, m.get("heroImageUrl"), hero):
                m.pop("heroImageBase64Encoded", None)
                m["deleteHeroImage"] = False
                continue
            m["heroImageBase64Encoded"] = encoded
            m["heroImageUrl"] = f"data:image/png;base64,{encoded}"
            m.pop("deleteHeroImage", None)
            if "hero" not in changed:
                changed.append("hero")
    if not changed:
        print("images: icon and hero already up to date")
        return
    parts.append(("appMetadata", "blob", "application/json", json.dumps(meta).encode()))
    body, ctype = multipart(parts)
    store.json_call("PUT", url, ok=(200, 201, 204), data=body, headers={"Content-Type": ctype})
    print(f"images saved: {', '.join(changed)}")


def replace_screenshots(store, dev, app_id, folder):
    """Upload the PNGs of folder in name order, then delete the screenshots that were there before."""
    files = sorted(f for f in os.listdir(folder) if f.lower().endswith(".png"))
    if not files:
        raise StoreError(f"no PNG files in {folder}")
    url = f"{API}/developers/{dev}/apps/{app_id}"
    old = screenshot_ids(store.json_call("GET", f"{url}/metadata?isShadowApp=false"))
    removed = 0

    def drop_old():
        nonlocal removed
        store.call("DELETE", f"{url}/screenshots/{old.pop(0)}?juniorAppUpdate=false", ok=(200, 202, 204))
        removed += 1

    done = 0
    for i, name in enumerate(files):
        with open(os.path.join(folder, name), "rb") as f:
            body, ctype = multipart([("screenshotFile", name, "image/png", f.read())])
        while True:
            try:
                store.call("POST", f"{url}/screenshots?orderValue={i}&juniorAppUpdate=false", ok=(200, 201, 204),
                           data=body, headers={"Content-Type": ctype, "Accept": "application/json"})
                done += 1
                break
            except StoreError as e:
                # The store has a limit on the number of screenshots: make room by removing an old one.
                if "additional screenshots" not in str(e) or not old:
                    if done:
                        print(f"::warning::store limit reached after {done} screenshots: {e}")
                        break
                    raise
                drop_old()
        if done < i + 1:   # limit reached, keep what is there
            break
    while old:
        drop_old()
    print(f"screenshots: {done} of {len(files)} uploaded, {removed} old removed")


if __name__ == "__main__":
    main()
