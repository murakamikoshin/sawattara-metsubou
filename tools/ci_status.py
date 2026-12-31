"""GitHub Actionsの状態を公開APIで見る。使い方: python3 tools/ci_status.py [件数]"""
import json, sys, urllib.request
R = "https://api.github.com/repos/murakamikoshin/sawattara-metsubou"
def get(u): return json.load(urllib.request.urlopen(u, timeout=20))
runs = get(f"{R}/actions/runs?per_page={sys.argv[1] if len(sys.argv) > 1 else 1}")["workflow_runs"]
for r in runs:
    print(r["id"], r["name"], r["status"], r["conclusion"], r["head_sha"][:7], r["html_url"])
    for j in get(r["jobs_url"])["jobs"]:
        for s in j["steps"]: print("   ", s["status"], s["conclusion"], s["name"])
        for a in get(j["check_run_url"] + "/annotations"): print("    !", a["path"], a["start_line"], a["message"][:300])
