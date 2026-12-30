#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh debug
dir=$(mktemp -d "$PWD/.build/ui.XXXXXX")
export TEGAMI_TEST_ROOT="$dir"
echo "$dir"
umask 077
scenario(){
 cp "Tests/$1.js" "$dir/scenario.js"
 TEGAMI_SCENARIO="$1" dist/debug/Tegami.app/Contents/MacOS/Tegami
 mv "$dir/screen.png" "$dir/$1.png"
}
scenario connection
scenario connectionSave
scenario setup
scenario origin
scenario usa
scenario registered
scenario updates
[[ $(sqlite3 "$dir/post.sqlite" "SELECT json_extract(value,'$.geography.origin.path.id') FROM state") == lyon ]]
scenario models
grep -qx 'BASE_URL=https://provider.example/v1' "$dir/.env"
grep -qx 'API_MODE=responses' "$dir/.env"
grep -qx 'API_KEY=offline-secret' "$dir/.env"
mv "$dir/.env" "$dir/saved.env"
echo 'MODEL_PROVIDER=ai-pixel' > "$dir/.env"
scenario astra
grep -qx 'MODEL_PROVIDER=ai-pixel' "$dir/.env"
mv "$dir/saved.env" "$dir/.env"
sqlite3 "$dir/post.sqlite" <<'SQL'
insert into mail(received,stamp,sent,due,opened,text) values
(1,'2026-11-12 11:11',1600000000,1600003600,1600003700,'秋天的第一封信。'),
(0,'2026-11-18 18:12',1600100000,1600104000,NULL,'上一封寄件。'),
(1,'2026-12-22 08:31',1600200000,1600205000,NULL,'今天寄来的第二封信。
这张纸上，留了一片叶子。');
SQL
sqlite3 "$dir/post.sqlite" "UPDATE mail SET city='里昂',zone='Europe/Paris' WHERE id=3;"
scenario inbox
scenario reopen
scenario archive
scenario writing
scenario dispatch
sqlite3 "$dir/post.sqlite" <<'SQL'
UPDATE mail SET sent=unixepoch()-8000,due=unixepoch()-6000,stamp='2026-12-25 09:11' WHERE id=4;
UPDATE mail SET sent=unixepoch()-600,due=unixepoch()+3500,stamp='2026-12-25 11:50' WHERE id=5;
INSERT INTO mail(received,stamp,sent,due,opened,text) VALUES
(1,'2026-12-25 11:35',unixepoch()-5100,unixepoch()-30,NULL,'未拆的正文不应出现在菜单里。');
SQL
scenario transit
sqlite3 "$dir/post.sqlite" "UPDATE mail SET due=unixepoch()-1 WHERE id=5;"
scenario delivered
[[ $(sqlite3 "$dir/post.sqlite" 'select count(*) from mail where received=1 and opened is null;') == 1 ]]
[[ $(sqlite3 "$dir/post.sqlite" 'select count(*) from mail_layout;') == 2 ]]
[[ $(sqlite3 "$dir/post.sqlite" 'select count(*) from calls;') == 0 ]]
[[ $(sqlite3 "$dir/post.sqlite" 'select count(*) from drafts;') == 2 ]]
echo "PASS WebKit, dock, reopen and persistence · offline"
