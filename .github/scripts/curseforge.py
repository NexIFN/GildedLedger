"""Send download/GildedLedger.zip to CurseForge. Part of Gilded Ledger (GPL-3.0-or-later).

  curseforge.py check    is the token accepted, and is the game version known? uploads nothing
  curseforge.py upload   upload the zip with download/CHANGELOG.md as its change notes
The token comes from the repository secret CF_API_TOKEN.
"""
import json, os, re, sys, uuid, zipfile
import urllib.error, urllib.request

PROJECT = 1910841
FOREVER = 88568                      # CurseForge's version type for WoW: Forever
SITE = os.environ.get("CF_SITE", "https://wow.curseforge.com")
ZIP, NOTES = "download/GildedLedger.zip", "download/CHANGELOG.md"


def stop(why):
    print("::error::" + why)
    sys.exit(1)


def call(path, token, data=None, kind=None):
    head = {"X-Api-Token": token, "User-Agent": "GildedLedger-release"}
    if kind:
        head["Content-Type"] = kind
    try:
        with urllib.request.urlopen(urllib.request.Request(SITE + path, data, head), timeout=180) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        stop("CurseForge answered %d: %s" % (e.code, " ".join(e.read(400).decode("utf-8", "replace").split())))
    except (OSError, ValueError) as e:
        # never try an upload again by itself: it may have arrived anyway
        stop("no clear answer from CurseForge (%s). Look at the project's files before running this again." % e)


def addon():
    with zipfile.ZipFile(ZIP) as z:
        toc = z.read("GildedLedger/GildedLedger.toc").decode("utf-8-sig")
    version = re.search(r"^## Version:\s*(\S+)", toc, re.M).group(1)
    numbers = re.findall(r"\d+", re.search(r"^## Interface:(.*)", toc, re.M).group(1))
    return version, ["%d.%d.%d" % (int(n) // 10000, int(n) // 100 % 100, int(n) % 100) for n in numbers]


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "check"
    token = os.environ.get("CF_API_TOKEN", "").strip()
    if not token:
        if mode == "check":
            print("::warning::the secret CF_API_TOKEN is not saved yet")
            return
        stop("the secret CF_API_TOKEN is not saved in this repository")
    version, wanted = addon()
    known = {v["name"]: v["id"] for v in call("/api/game/versions", token) if v.get("gameVersionTypeID") == FOREVER}
    ids = [known[w] for w in wanted if w in known]
    print("addon %s, game versions %s, CurseForge knows %s" % (version, wanted, sorted(known)))
    if not ids:
        stop("CurseForge knows none of the addon's game versions")
    if mode != "upload":
        print("::notice::token accepted, ready to upload")
        return
    with open(NOTES, encoding="utf-8") as f:
        notes = f.read()
    if version not in notes.split("\n", 1)[0]:
        stop("CHANGELOG.md is not for version " + version)
    meta = {"displayName": "Gilded Ledger " + version, "changelog": notes, "changelogType": "markdown",
            "gameVersions": ids, "releaseType": "release"}
    line = "gl" + uuid.uuid4().hex
    with open(ZIP, "rb") as f:
        body = (("--%s\r\nContent-Disposition: form-data; name=\"metadata\"\r\n\r\n%s\r\n--%s\r\n"
                 "Content-Disposition: form-data; name=\"file\"; filename=\"GildedLedger-%s.zip\"\r\n"
                 "Content-Type: application/zip\r\n\r\n") % (line, json.dumps(meta), line, version)).encode()
        body += f.read() + ("\r\n--%s--\r\n" % line).encode()
    answer = call("/api/projects/%d/upload-file" % PROJECT, token, body, "multipart/form-data; boundary=" + line)
    if not answer.get("id"):
        stop("CurseForge gave no file number back: %s" % str(answer)[:300])
    print("::notice::uploaded %s, CurseForge file %s" % (version, answer["id"]))


main()
