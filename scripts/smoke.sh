#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh debug
dir=$(mktemp -d "$PWD/.build/ui.XXXXXX")
export TEGAMI_TEST_ROOT="$dir"
echo "$dir"
umask 077
echo 'DEEPSEEK_API_KEY=offline-fixture' > "$dir/.env"
scenario(){
 cp "Tests/$1.js" "$dir/scenario.js"
 dist/debug/Tegami.app/Contents/MacOS/Tegami
 mv "$dir/screen.png" "$dir/$1.png"
}
scenario setup
scenario registered
sqlite3 "$dir/post.sqlite" <<'SQL'
insert into mail(received,stamp,sent,due,opened,text) values
(1,'2026-11-12 11:11',1600000000,1600003600,1600003700,'秋天的第一封信。'),
(0,'2026-11-18 18:12',1600100000,1600104000,NULL,'上一封寄件。'),
(1,'2026-12-22 08:31',1600200000,1600205000,NULL,'今天寄来的第二封信。
这张纸上，留了一片叶子。');
SQL
scenario inbox
scenario reopen
scenario archive
[[ $(sqlite3 "$dir/post.sqlite" 'select count(*) from calls;') == 0 ]]
[[ $(sqlite3 "$dir/post.sqlite" 'select count(*) from drafts;') == 2 ]]
echo "PASS WebKit, dock, reopen and persistence · offline"
