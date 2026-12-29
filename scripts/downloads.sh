#!/bin/sh
# Adds today's totals to downloads.csv in the folder named, and writes a page about them beside it.
# GitHub counts downloads by itself but keeps only totals, so .github/workflows/downloads.yml runs this once a day.
set -eu
dir=${1:?name a folder}
csv=$dir/downloads.csv
day=$(date -u +%F)
all=$(gh api "repos/${GITHUB_REPOSITORY:-sharibkabani/bloodmail}/releases?per_page=100" --paginate --jq '.[].assets[] | "\(.name) \(.download_count)"')
# People download Bloodmail.dmg. Installed copies ask for appcast.xml once a day, and fetch Bloodmail-update.dmg.
now=$(echo "$all" | awk '{ n[$1] += $2 } END { printf "%d,%d,%d", n["Bloodmail.dmg"], n["Bloodmail-update.dmg"], n["appcast.xml"] }')
[ -f "$csv" ] || echo "day,downloads,updates,checks" > "$csv"
{ grep -v "^$day," "$csv"; echo "$day,$now"; } > "$csv.new"
mv "$csv.new" "$csv"
awk -F, '
  NR > 1 { d[++n] = $1; got[n] = $2; up[n] = $3; ask[n] = $4 }
  END {
    print "# Bloodmail downloads\n"
    printf "**%d** downloads so far. Updated %s.\n\n", got[n], d[n]
    from = n > 30 ? n - 29 : 1
    if (n > 1) {
      for (i = from; i <= n; i++) { x = x (i > from ? ", " : "") "\"" substr(d[i], 6) "\""; y = y (i > from ? ", " : "") got[i] }
      printf "```mermaid\nxychart-beta\n  title \"Downloads in all\"\n  x-axis [%s]\n  y-axis \"downloads\" 0 --> %d\n  line [%s]\n```\n\n", x, got[n] + 1, y
    }
    print "| Day | New downloads | Downloads in all | Updates fetched | Copies in use, about |\n|---|---:|---:|---:|---:|"
    for (i = n; i >= from; i--) printf "| %s | %d | %d | %d | %s |\n", d[i], got[i] - got[i-1], got[i], up[i] - up[i-1], (i > 1 ? ask[i] - ask[i-1] : "–")
    print "\nThese are GitHub’s own counts, with every download in them, repeats and programs included. An open copy of Bloodmail asks for updates once a day, so the last column is about how many were in use. Nothing here says who anybody is."
  }' "$csv" > "$dir/README.md"
