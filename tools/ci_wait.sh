#!/bin/sh
# 最新の実行が終わるまで待ち、結果とエラーの注記を出す
R=https://api.github.com/repos/murakamikoshin/sawattara-metsubou
for i in $(seq 1 ${1:-18}); do
  python3 - "$R" <<'P' && exit 0
import json,sys,urllib.request
g=lambda u:json.load(urllib.request.urlopen(u,timeout=20))
r=g(sys.argv[1]+"/actions/runs?per_page=1")["workflow_runs"][0]
if r["status"]!="completed": sys.exit(1)
print(r["name"],r["conclusion"],r["head_sha"][:7])
if r["conclusion"]!="success":
    for j in g(r["jobs_url"])["jobs"]:
        for a in g(j["check_run_url"]+"/annotations"): print("!",a["message"][:400])
P
  sleep 30
done
echo まだ終わっていない
