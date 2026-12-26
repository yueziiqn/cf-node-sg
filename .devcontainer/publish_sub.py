import base64
import json
import os
import pathlib
import sys
import urllib.error
import urllib.request


def main() -> int:
    host = sys.argv[1] if len(sys.argv) > 1 else "unknown"
    token = os.environ.get("GITHUB_TOKEN", "").strip()
    repo = os.environ.get("GITHUB_REPO", "").strip()
    branch = os.environ.get("SUB_BRANCH", "sub").strip()
    path = os.environ.get("SUB_PATH", "").strip()
    if not all([token, repo, path]):
        print("[publish] missing GITHUB_TOKEN / GITHUB_REPO / SUB_PATH")
        return 1

    state = pathlib.Path.home() / ".config" / "cf-node"
    sub_content = (state / "sub.txt").read_text().strip()
    # The GitHub Contents API expects the file body base64-encoded. Our file
    # body is itself a base64 subscription, so encode it once more for the API.
    content = base64.b64encode(sub_content.encode()).decode()
    api = f"https://api.github.com/repos/{repo}/contents/{path}"
    headers = {
        "Authorization": f"Bearer {token}",
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": "cf-node-sg",
    }

    sha = None
    req = urllib.request.Request(f"{api}?ref={branch}", headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            sha = json.load(resp).get("sha")
    except urllib.error.HTTPError as e:
        if e.code != 404:
            print(f"[publish] GET failed: HTTP {e.code} {e.read()[:500]!r}")
            return 1

    body = {
        "message": f"update subscription for {host}",
        "content": content,
        "branch": branch,
    }
    if sha:
        body["sha"] = sha

    req = urllib.request.Request(
        api, data=json.dumps(body).encode(), headers=headers, method="PUT"
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            print(f"[publish] updated {repo}:{branch}:{path} HTTP {resp.status}")
    except urllib.error.HTTPError as e:
        print(f"[publish] PUT failed: HTTP {e.code} {e.read()[:1000]!r}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
