#!/usr/bin/env bash
# 偽物のスマホ部品（termux-* コマンド）を使って、bin/ の道具の動きを確かめる。
#   bash tests/unit.sh
# 必要なもの: bash, jq

cd "$(dirname "$0")/.." || exit 1
root=$(pwd)
fake=$(mktemp -d)
log="$fake/log"
trap 'rm -rf "$fake"' EXIT

ok=0; ng=0
pass() { echo "  OK  $1"; ok=$((ok + 1)); }
fail() { echo "  NG  $1"; ng=$((ng + 1)); }
check() { if grep -qF -- "$2" "$log"; then pass "$1"; else fail "$1（「$2」が無い）"; fi; }
check_not() { if grep -qF -- "$2" "$log"; then fail "$1（「$2」がある）"; else pass "$1"; fi; }

# 偽物の部品: 呼ばれたことを log に書く
for c in termux-vibrate termux-tts-speak termux-toast termux-notification termux-notification-remove \
         termux-wake-lock termux-wake-unlock setsid; do
    printf '#!/usr/bin/env bash\necho "%s $*" >> "%s"\n' "$c" "$log" > "$fake/$c"
done
# 偽物の sleep: 1 回目で親（道具）を終わらせる
printf '#!/usr/bin/env bash\nkill -TERM $PPID\n' > "$fake/sleep"
# 偽物の電池: FAKE_P と FAKE_S で中身を決める
cat > "$fake/termux-battery-status" << 'EOF'
#!/usr/bin/env bash
printf '{\n  "percentage": %s,\n  "status": "%s"\n}\n' "$FAKE_P" "$FAKE_S"
EOF
# 偽物のセンサー: FAKE_VALUES の行を本物と同じ形の JSON で流す。-c は止めた記録だけ
cat > "$fake/termux-sensor" << EOF
#!/usr/bin/env bash
if [ "\$1" = "-c" ]; then echo "sensor-cleanup" >> "$log"; exit 0; fi
echo "sensor \$*" >> "$log"
echo '{}'
while IFS= read -r v; do
    [ -n "\$v" ] && printf '{\n  "LSM6DSL Accelerometer": {\n    "values": [\n      %s\n    ]\n  }\n}\n' "\$v"
done <<< "\$FAKE_VALUES"
EOF
# 偽物の pkill: FAKE_MPV=1 なら mpv が動いていたことにする
cat > "$fake/pkill" << EOF
#!/usr/bin/env bash
echo "pkill \$*" >> "$log"
[ "\$FAKE_MPV" = "1" ]
EOF
# 偽物の mpv の受け口: FAKE_PAUSE（true / false）があれば、mpv が返事をしたことにする
cat > "$fake/socat" << EOF
#!/usr/bin/env bash
while IFS= read -r l; do echo "socat \$l" >> "$log"; done
[ -n "\$FAKE_PAUSE" ] || exit 1
echo '{"data":null,"request_id":0,"error":"success"}'
echo '{"event":"pause"}'
echo "{\"data\":\$FAKE_PAUSE,\"request_id\":2,\"error\":\"success\"}"
EOF
# 偽物の pgrep: FAKE_RUNNING に書いた道具が動いていることにする
cat > "$fake/pgrep" << EOF
#!/usr/bin/env bash
for d in \$FAKE_RUNNING; do [[ "\$2" == */"\$d" ]] && exit 0; done
exit 1
EOF
chmod +x "$fake"/*
export PATH="$fake:$PATH"

run() { : > "$log"; { timeout 5 bash "$@" > /dev/null 2>&1; } 2> /dev/null; }

echo "denchi"
FAKE_P=15 FAKE_S=DISCHARGING run bin/denchi
check "15% で知らせる" "termux-tts-speak 電池が残り15パーセントです"
check "震える" "termux-vibrate -f"
FAKE_P=80 FAKE_S=DISCHARGING run bin/denchi
check_not "80% では知らせない" "termux-tts-speak"
FAKE_P=15 FAKE_S=CHARGING run bin/denchi
check_not "充電中は知らせない" "termux-tts-speak"
FAKE_P=50 FAKE_S=DISCHARGING run bin/denchi 50
check "基準を 50 にすると 50% で知らせる" "termux-tts-speak 電池が残り50パーセントです"
run bin/denchi abc
check_not "数字でない基準ははじく" "termux-tts-speak"

echo "furu"
shake=$'0.1, 0.2, 9.7\n3, 4, 12\n15, 18, 9\n0, 0, 9.8'   # 強さ 9, 13, 25, 9
calm=$'0.1, 0.2, 9.7\n3, 4, 12\n0, 0, 9.8'
FAKE_VALUES=$shake FAKE_MPV=1 run bin/furu
check "加速度センサーを使う" "sensor -s Accelerometer"
check "強く振ると mpv を止める" "pkill mpv"
check "止めたら震える" "termux-vibrate -f -d 300"
check "止めたら知らせる" "termux-toast 再生を止めました"
check "終わるとセンサーを止める" "sensor-cleanup"
FAKE_VALUES=$calm FAKE_MPV=1 run bin/furu
check_not "揺れが小さいときは止めない" "pkill"
FAKE_VALUES=$shake FAKE_MPV=1 run bin/furu 30
check_not "基準 30 なら強さ 25 では止めない" "pkill"
FAKE_VALUES=$shake FAKE_MPV=0 run bin/furu
check "mpv が動いていなくても探しには行く" "pkill mpv"
check_not "mpv が無ければ震えない" "termux-vibrate"
: > "$log"; out=$(FAKE_VALUES=$shake timeout 5 bash bin/furu miru 2>/dev/null)
check_not "miru では止めない" "pkill"
if [ "$(echo "$out" | tail -n +2 | tr '\n' ' ')" = "9 13 25 9 " ]; then pass "miru で強さの数字が出る"; else fail "miru の数字が違う: $out"; fi

echo "rimokon"
b=$(command -v bash)   # 画面の外から呼ぶときは、この bash を名指しする
run bin/rimokon
check "通知を出す" "termux-notification --id termux-asobi-rimokon"
check "一時停止のボタン" "--button1-action $b $root/bin/rimokon yasumi"
check "止めるボタン" "--button2-action $b $root/bin/rimokon tomeru"
check "消すボタン" "--button3-action $b $root/bin/rimokon kesu"
FAKE_PAUSE=true run bin/rimokon yasumi
check "mpv に一時停止の切りかえを送る" 'socat {"command":["cycle","pause"]}'
check "一時停止したら知らせる" "termux-toast 一時停止しました"
FAKE_PAUSE=false run bin/rimokon yasumi
check "再開したら知らせる" "termux-toast 再開しました"
FAKE_PAUSE= run bin/rimokon yasumi
check "mpv が無ければそう知らせる" "termux-toast いまは再生していません"
FAKE_MPV=1 run bin/rimokon tomeru
check "止めるボタンで mpv を止める" "pkill mpv"
check "止めたら知らせる" "termux-toast 再生を止めました"
FAKE_MPV=0 run bin/rimokon tomeru
check "止めるものが無ければそう知らせる" "termux-toast いまは再生していません"
run bin/rimokon kesu
check "消すボタンで通知を消す" "termux-notification-remove termux-asobi-rimokon"

echo "mihari"
FAKE_RUNNING= run bin/mihari furu 25
check "スリープさせない" "termux-wake-lock"
check "furu を bash 名指しで裏で始める" "setsid nohup $b $root/bin/furu 25"
check "始めたら知らせる" "termux-toast 振ったら止める見張りを始めました"
FAKE_RUNNING=furu run bin/mihari furu
check_not "動いていれば 2 つ目は始めない" "setsid"
check "もう動いていると知らせる" "もう動いています"
FAKE_RUNNING= run bin/mihari denchi
check "denchi を bash 名指しで裏で始める" "setsid nohup $b $root/bin/denchi"
run bin/mihari yame
check "furu をやめる" "pkill -f $root/bin/furu"
check "denchi をやめる" "pkill -f $root/bin/denchi"
check "センサーを止める" "sensor-cleanup"
check "スリープの禁止をとく" "termux-wake-unlock"
out=$(FAKE_RUNNING=denchi bash bin/mihari 2>/dev/null)
if [[ "$out" == *"振ったら止める見張り: 止まっています"* && "$out" == *"電池の見張り: 動いています"* ]]; then
    pass "動いている見張りを表示する"; else fail "表示が違う: $out"; fi

echo "kyouyuu（共有から yt-fzf を開く）"
yf="$fake/yt-fzf-nise"
printf '#!/usr/bin/env bash\necho "yt-fzf $*" >> "%s"\n' "$log" > "$yf"
: > "$log"; KYOUYUU_YTFZF=$yf bash bin/kyouyuu "曲の題名 https://youtu.be/abc?si=xyz" < /dev/null > /dev/null
check "文字の中から URL を取り出して yt-fzf に渡す" "yt-fzf https://youtu.be/abc?si=xyz"
check "通知にリモコンを出す" "termux-notification --id termux-asobi-rimokon"
: > "$log"; KYOUYUU_YTFZF=$yf bash bin/kyouyuu "https://www.youtube.com/watch?v=abc&list=PL1" < /dev/null > /dev/null
check "& の入った URL もそのまま渡す" "yt-fzf https://www.youtube.com/watch?v=abc&list=PL1"
: > "$log"; out=$(KYOUYUU_YTFZF=$yf bash bin/kyouyuu "ただの文字" < /dev/null); rc=$?
check_not "URL が無ければ yt-fzf を開かない" "yt-fzf"
if [ "$rc" = 1 ] && [[ "$out" == *"アドレス（https://…）がありませんでした"* ]]; then
    pass "URL が無いと知らせる"; else fail "URL が無いときの表示: $out"; fi
out=$(KYOUYUU_YTFZF=$fake/nai bash bin/kyouyuu "https://youtu.be/abc" < /dev/null)
if [[ "$out" == *"yt-fzf が入っていません"* ]]; then pass "yt-fzf が無いと知らせる"; else fail "yt-fzf が無いときの表示: $out"; fi

echo "settei（install.sh の設定づくり）"
h=$(mktemp -d)
HOME=$h PREFIX=/p XDG_CONFIG_HOME= bash lib/settei.sh > /dev/null
HOME=$h PREFIX=/p XDG_CONFIG_HOME= bash lib/settei.sh > /dev/null
if [ "$(grep -c '^input-ipc-server=~~/socket$' "$h/.config/mpv/mpv.conf")" = 1 ]; then
    pass "mpv の設定を 1 回だけ足す"; else fail "mpv の設定: $(cat "$h/.config/mpv/mpv.conf")"; fi
for b in yt-fzf tasks/振ったら止める tasks/電池見張り tasks/見張りをやめる tasks/リモコンを出す; do
    if [ -x "$h/.shortcuts/$b" ] && [ "$(head -1 "$h/.shortcuts/$b")" = "#!/p/bin/bash" ]; then
        pass "ボタン $b"; else fail "ボタン $b が無いか、1 行目が違う"; fi
done
if grep -qx "exec yt-fzf" "$h/.shortcuts/yt-fzf" && grep -qF "$root/bin/rimokon" "$h/.shortcuts/yt-fzf"; then
    pass "yt-fzf ボタンはリモコンを出してから始める"; else fail "yt-fzf ボタンの中身"; fi
if grep -qF "\"$root/bin/mihari\" yame" "$h/.shortcuts/tasks/見張りをやめる"; then
    pass "やめるボタンの中身"; else fail "やめるボタンの中身"; fi
# ボタンからは termux-exec の手助けが無く、#!/usr/bin/env bash が使えない。bin/ の道具は必ず bash を名指しして呼ぶ
nashi=$(grep -rh "$root/bin/" "$h/.shortcuts" | grep -vF "\"/p/bin/bash\" \"$root/bin/")
if [ -z "$nashi" ]; then pass "ボタンは bin/ の道具を bash 名指しで呼ぶ"; else fail "bash を名指ししていない行: $nashi"; fi
printf 'input-ipc-server=/tmp/my-sock\n' > "$h/.config/mpv/mpv.conf"
HOME=$h PREFIX=/p XDG_CONFIG_HOME= bash lib/settei.sh > /dev/null
if [ "$(cat "$h/.config/mpv/mpv.conf")" = "input-ipc-server=/tmp/my-sock" ]; then
    pass "自分で書いた mpv の設定は変えない"; else fail "mpv の設定を書きかえてしまった"; fi
o="$h/bin/termux-url-opener"
if [ -x "$o" ] && [ "$(head -1 "$o")" = "#!/p/bin/bash" ] && grep -qxF "exec \"/p/bin/bash\" \"$root/bin/kyouyuu\" \"\$@\"" "$o"; then
    pass "共有の受け口は bash 名指しで kyouyuu を呼ぶ"; else fail "共有の受け口の中身: $(cat "$o")"; fi
printf '#!/bin/sh\necho jibun\n' > "$o"
HOME=$h PREFIX=/p XDG_CONFIG_HOME= bash lib/settei.sh > /dev/null
if grep -qx "echo jibun" "$o"; then pass "自分で作った共有の受け口は変えない"; else fail "自分の termux-url-opener を書きかえてしまった"; fi
rm -rf "$h"

echo "rimokon と本物の mpv（mpv と socat があるときだけ）"
if PATH=${PATH#"$fake:"} command -v mpv > /dev/null && PATH=${PATH#"$fake:"} command -v socat > /dev/null; then
    h=$(mktemp -d); t=$(mktemp -d)
    printf '#!/usr/bin/env bash\necho "termux-toast $*" >> "%s"\n' "$log" > "$t/termux-toast"
    chmod +x "$t/termux-toast"
    honmono="$t:${PATH#"$fake:"}"
    HOME=$h XDG_CONFIG_HOME= bash lib/settei.sh > /dev/null
    HOME=$h XDG_CONFIG_HOME= PATH=$honmono mpv --ao=null --vid=no --really-quiet 'av://lavfi:sine=d=60' &
    mpid=$!
    for _ in $(seq 50); do [ -S "$h/.config/mpv/socket" ] && break; PATH=$honmono sleep 0.1; done
    jissai() { : > "$log"; HOME=$h XDG_CONFIG_HOME= PATH=$honmono bash bin/rimokon "$@"; }
    jissai yasumi; check "本物の mpv が一時停止する" "termux-toast 一時停止しました"
    jissai yasumi; check "本物の mpv が再開する" "termux-toast 再開しました"
    kill "$mpid" 2> /dev/null; wait "$mpid" 2> /dev/null
    jissai yasumi; check "mpv が終わったあとは、再生していないと知らせる" "termux-toast いまは再生していません"
    rm -rf "$h" "$t"
else
    echo "  （mpv か socat が無いので、とばします）"
fi

echo "共通"
for f in bin/* install.sh lib/*.sh; do
    if bash -n "$f"; then pass "$f の書き方"; else fail "$f の書き方"; fi
done
for f in bin/*; do
    if [ -x "$f" ]; then pass "$f に実行権限"; else fail "$f に実行権限が無い"; fi
done

echo
echo "結果: OK $ok / NG $ng"
[ "$ng" -eq 0 ]
