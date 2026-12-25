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
for c in termux-vibrate termux-tts-speak termux-toast termux-notification termux-notification-remove termux-open-url \
         termux-wake-lock termux-wake-unlock setsid; do
    printf '#!/usr/bin/env bash\necho "%s $*" >> "%s"\n' "$c" "$log" > "$fake/$c"
done
# 偽物の定期実行: 頼まれた中身を log に書き、本物と同じ形の返事をする。FAKE_JOB=ng なら頼めない
cat > "$fake/termux-job-scheduler" << EOF
#!/usr/bin/env bash
echo "job \$*" >> "$log"
case "\$1" in
    --pending) echo "\${FAKE_PENDING:-No jobs found}" ;;
    --script)  [ "\$FAKE_JOB" = "ng" ] && exit 1
               echo "Scheduling Job 20261: \$2    (periodic: 900000ms) - response 1" ;;
esac
EOF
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
FAKE_P=15 FAKE_S=DISCHARGING run bin/denchi ikkai 20
check "ikkai: 1 回だけ調べて知らせる" "termux-tts-speak 電池が残り15パーセントです"
FAKE_P=null FAKE_S=x run bin/denchi ikkai 20
check_not "ikkai: 電池の様子が読めなければ何もしない" "termux-tts-speak"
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
old_home=$HOME; export HOME="$fake/home"; mkdir -p "$HOME"; jobf="$HOME/.termux-asobi/denchi-job"
FAKE_P=80 FAKE_S=DISCHARGING FAKE_RUNNING= run bin/mihari denchi 30
check "denchi は Android の定期実行に頼む" "job --script $jobf --job-id 20261 --period-ms 900000"
check "電池が少なくても・ネットが無くても動くようにする" "--battery-not-low false --network none"
check_not "denchi のためにスリープを止めない" "termux-wake-lock"
check_not "頼めたら裏では動かさない" "setsid"
check "始めたら知らせる（denchi）" "termux-toast 電池の見張りを始めました"
: > "$log"; FAKE_P=25 FAKE_S=DISCHARGING timeout 5 "$jobf" > /dev/null 2>&1
check "定期実行のファイルをそのまま動かすと、基準 30 で知らせる" "termux-tts-speak 電池が残り25パーセントです"
FAKE_RUNNING= FAKE_PENDING="Pending Job 20261: $jobf    (periodic: 900000ms)" run bin/mihari denchi
check "定期実行に入っていれば、もう動いていると知らせる" "もう動いています"
check_not "二重に頼まない" "job --script"
out=$(FAKE_RUNNING= FAKE_PENDING="Pending Job 20261: $jobf    (periodic: 900000ms)" bash bin/mihari 2>/dev/null)
if [[ "$out" == *"電池の見張り: 動いています"* ]]; then pass "定期実行も「動いています」と表示する"; else fail "表示が違う: $out"; fi
FAKE_RUNNING= run bin/mihari denchi abc
check_not "数字でない基準では頼まない" "job --script"
FAKE_JOB=ng FAKE_RUNNING= run bin/mihari denchi
check "頼めないときは bash 名指しで裏で始める" "setsid nohup $b $root/bin/denchi"
check_not "そのときもスリープを止めない" "termux-wake-lock"
run bin/mihari yame
check "furu をやめる" "pkill -f $root/bin/furu"
check "denchi をやめる" "pkill -f $root/bin/denchi"
check "定期実行もやめる" "job --cancel --job-id 20261"
if [ ! -e "$jobf" ]; then pass "定期実行のファイルを片付ける"; else fail "定期実行のファイルが残っている"; fi
export HOME="$old_home"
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

echo "gamen（Termux:GUI の画面）"
# 偽物の yt-fzf: 呼ばれ方を記録し、FAKE_YT_RC で終わる。検索なら 2 件、保存なら保存先を出す
cat > "$fake/yt-fzf" << EOF
#!/usr/bin/env bash
echo "yt-fzf \$*" >> "$log"
case "\$1" in
    --search) printf '[ch] 曲 [3:00]\tid1\tnot_live\n[LIVE] [ch] 配信\tid2\tis_live\n' ;;
    --save) printf '\033[38;5;46m [ 完了 ] \033[0m\n  保存先: /dl/曲.m4a\n'
            [ "\${FAKE_YT_RC:-0}" = 1 ] && echo "ERROR: Unable to download" ;;
esac
exit \${FAKE_YT_RC:-0}
EOF
# 偽物の Termux:GUI の部品（tgui-bash）。本物と同じく、返事と知らせを coproc（裏で動く相手との
# つなぎ口）で受け渡す。子のシェルの中から返事を読むと、本物のスマホと同じく失敗させる
# （log に「子のシェルで読んだ」と書く）。
# 作った部品は log に「gui 作る 種類 id=番号 aid=… 親=… 文字=…」と書く。
# 押したことにするのは FAKE_EVENTS の行（「click 文字」= その文字の部品を押す、「close」= 画面を閉じる）。
# 押す前に、その文字の部品ができるのを待つ。
cat > "$fake/tgui-bash" << 'NISE'
#!/usr/bin/env bash
declare -r tgc_activity_tid=tid tgc_activity_dialog=dialog tgc_create_text=text
declare -r tgc_create_vertical=vertical tgc_create_single_line=singleline
declare -r tgc_view_wrap_content='"WRAP_CONTENT"' tgc_ev_click=click tgc_ev_destroy=destroy
RS=$'\x1e'
kiroku() { echo "gui $*" >> "$log"; }
# 返事をする相手: 届いた命令（JSON）を見て、作ったものを記録し、返事が要るものには返事をする
kotaeru() {
    local m n=0 meth text
    while IFS= read -r -d "$RS" m; do
        meth=$(jq -r '.method' <<< "$m")
        case "$meth" in
            newActivity)
                n=$((n + 1))
                kiroku "画面 $n 小窓=$(jq -r '.params.dialog // false' <<< "$m") tid=$(jq -r '.params.tid // ""' <<< "$m")"
                if [ "$(jq -r '.params.tid // ""' <<< "$m")" = "" ]; then printf '[%s,100]%s' "$n" "$RS"; else printf '%s%s' "$n" "$RS"; fi ;;
            create*)
                n=$((n + 1))
                text=$(jq -r '.params.text // ""' <<< "$m")
                kiroku "作る ${meth#create} id=$n aid=$(jq -r '.params.aid' <<< "$m") 親=$(jq -r '.params.parent // ""' <<< "$m") 文字=$text"
                printf '%s%s' "$n" "$RS" ;;
            getText) printf '%s%s' "$(jq -n --arg t "$FAKE_TEXT" '$t')" "$RS" ;;
            setText) kiroku "文字を変える $(jq -r '.params.id' <<< "$m") $(jq -r '.params.text' <<< "$m")" ;;
            finishActivity) kiroku "閉じる $(jq -r '.params.aid' <<< "$m")" ;;
            deleteChildren) kiroku "中身を消す $(jq -r '.params.id' <<< "$m")" ;;
        esac
    done
}
# 知らせを出す相手
shiraseru() {
    local line id aid
    while IFS= read -r line; do
        if [ "$line" = close ]; then
            printf '{"type":"destroy","value":{"aid":1,"finish":true}}%s' "$RS"; continue
        fi
        # sleep は偽物（親を止める）なので、本物を呼ぶ
        for _ in $(command -p seq 100); do grep -qF "文字=${line#click }" "$log" && break; command -p sleep 0.05; done
        id=$(grep -F "文字=${line#click }" "$log" | tail -1)
        aid=${id#*aid=}; aid=${aid%% *}; id=${id#*id=}; id=${id%% *}
        printf '{"type":"click","value":{"aid":%s,"id":%s}}%s' "$aid" "$id" "$RS"
    done <<< "$FAKE_EVENTS"
    command -p sleep 5
}
coproc tg__main { kotaeru; }
exec 3>&2 2>/dev/null
coproc tg__event { exec 2>&3 3>&-; shiraseru; }
exec 2>&3 3>&-
# 終わるときは、返事をする相手が残りの命令を記録し終えるのを待つ
owari() { local p="$tg__main_PID" q="$tg__event_PID"; eval "exec ${tg__main[1]}>&-"; wait "$p" 2> /dev/null; kill "$q" 2> /dev/null; }
trap owari EXIT
tg_json_send() {
    local s='{"method":"'"$1"'","params":{' k
    if [ -n "${2:-}" ]; then local -n tg_jp="$2"; for k in "${!tg_jp[@]}"; do s+='"'"$k"'":'"${tg_jp[$k]},"; done; fi
    s="${s%,}}}"
    printf '%s%s' "$s" "$RS" >&"${tg__main[1]}"
}
tg_str_quote() { jq -n --arg t "$1" '$t'; }
tg_msg_recv() {
    [ "$BASH_SUBSHELL" -eq 0 ] || kiroku "子のシェルで読んだ"
    local buf; IFS= read -r -s -d "$RS" -u "${tg__main[0]}" buf; echo -n "$buf"
}
tg__create() {
    local -n tg_a="$3"; declare -A tg_c=([aid]="$2"); local k
    for k in "${!tg_a[@]}"; do tg_c[$k]="${tg_a[$k]}"; done
    [ -v 4 ] && tg_c[parent]="$4"
    [ -v "tg_c[text]" ] && tg_c[text]="$(tg_str_quote "${tg_c[text]}")"
    tg_json_send "$1" tg_c; tg_msg_recv
}
tg_create_linear() { tg__create createLinearLayout "$@"; }
tg_create_edit() { tg__create createEditText "$@"; }
tg_create_button() { tg__create createButton "$@"; }
tg_create_text() { tg__create createTextView "$@"; }
tg_create_nested_scroll() { tg__create createNestedScrollView "$@"; }
tg_activity_finish() { declare -A tg_l=([aid]="$1"); tg_json_send finishActivity tg_l; }
tg_view_text() { declare -A tg_l=([aid]="$1" [id]="$2" [text]="$(tg_str_quote "$3")"); tg_json_send setText tg_l; }
tg_view_delete_children() { declare -A tg_l=([aid]="$1" [id]="$2"); tg_json_send deleteChildren tg_l; }
tg_activity_hide_soft_keyboard() { :; }
tg_view_height() { :; }; tg_view_linear() { :; }; tg_view_margin() { :; }
s="$1"; shift
# shellcheck disable=SC1090
. "$s" "$@"
NISE
chmod +x "$fake/yt-fzf" "$fake/tgui-bash"
gamen() { : > "$log"; GAMEN_YTFZF="$fake/yt-fzf" GAMEN_TGUI="$fake/tgui-bash" log="$log" timeout 10 bash bin/gamen "$@" > /dev/null 2>&1; }

FAKE_TEXT="沖縄 民謡" FAKE_EVENTS=$'click 検索\nclick [ch] 曲 [3:00]\nclick 音声を保存…（形式を選ぶ）\nclick MP3（どの機器でも聞ける）\nclose' gamen
check "言葉で検索する" "yt-fzf --search 沖縄 民謡"
check "検索結果をボタンにする" "文字=[ch] 曲 [3:00]"
check "件数を知らせる" "2 件。聞きたい動画を押してください"
check "選ぶと小さな窓が開く" "小窓=true tid=100"
mado=$(grep -o 'gui 画面 [0-9]* 小窓=true' "$log" | cut -d' ' -f3)
check "小窓に題名を出す" "aid=$mado 親=$(grep -o "作る LinearLayout id=[0-9]* aid=$mado" "$log" | cut -d= -f2 | cut -d' ' -f1) 文字=[ch] 曲 [3:00]"
check "音声の形式を聞く" "文字=音声の形式を選んでください"
check "形式は 5 つから選べる" "文字=FLAC（編集用・ファイルが大きい）"
check "選んだ形式で、音声の保存を裏で始める" "setsid nohup $b $root/bin/gamen hozon audio https://www.youtube.com/watch?v=id1 [ch] 曲 [3:00] mp3"
check "形式を聞くときは小窓を閉じる" "gui 閉じる $mado"
katachi=$(grep -o 'gui 画面 [0-9]* 小窓=true' "$log" | sed -n 2p | cut -d' ' -f3)
check "保存を始めたら形式の窓を閉じる" "gui 閉じる $katachi"
check_not "画面の中では保存を待たない" "yt-fzf --save"
check_not "Termux:GUI の返事を子のシェルで読まない" "子のシェルで読んだ"

FAKE_TEXT="x" FAKE_EVENTS=$'click 検索\nclick [ch] 曲 [3:00]\nclick 音だけ聞く\nclick 一時停止 / 再開\nclick 止める\nclose' gamen
check "聞くを押すと裏で再生する" "setsid nohup $b $root/bin/gamen kiku https://www.youtube.com/watch?v=id1"
check "一時停止ボタンはリモコンを使う" "socat"
check "止めるボタンで mpv を止める" "pkill mpv"

FAKE_TEXT="x" FAKE_EVENTS=$'click 検索\nclick [ch] 曲 [3:00]\nclick 動画を保存…（画質を選ぶ）\nclick 720p（ファイルが小さめ）\nclose' gamen
check "動画の画質を聞く" "文字=動画の画質を選んでください"
check "選んだ画質で、動画の保存を裏で始める" "setsid nohup $b $root/bin/gamen hozon video https://www.youtube.com/watch?v=id1 [ch] 曲 [3:00] 720"

FAKE_TEXT="x" FAKE_EVENTS=$'click 検索\nclick [ch] 曲 [3:00]\nclick 動画を保存…（画質を選ぶ）\nclick やめる\nclose' gamen
check_not "やめるなら保存しない" "hozon"

FAKE_TEXT="x" FAKE_EVENTS=$'click 検索\nclick [LIVE] [ch] 配信\nclick YouTube で見る\nclose' gamen
check "配信中は保存できないと知らせる" "文字=ライブ配信中・配信前の動画は保存できません"
check_not "配信中は保存ボタンを出さない" "文字=音声を保存"
check_not "配信中は動画の保存ボタンも出さない" "文字=動画を保存"
check "YouTube で見る" "termux-open-url https://www.youtube.com/watch?v=id2"

FAKE_TEXT="  " FAKE_EVENTS=$'click 検索\nclose' gamen
check "言葉が空なら知らせる" "検索する言葉を入れてください"
check_not "言葉が空なら検索しない" "yt-fzf --search"

: > "$log"; GAMEN_TGUI="$fake/nai" bash bin/gamen > "$fake/out" 2>&1
if grep -q "pkg install termux-gui-bash" "$fake/out"; then pass "部品が無ければ入れ方を出す"; else fail "部品が無いときの表示"; fi

# 裏で動く部分
: > "$log"; GAMEN_YTFZF="$fake/yt-fzf" bash bin/gamen hozon audio "https://youtu.be/a" "曲" > /dev/null 2>&1
check "保存は yt-fzf に任せる" "yt-fzf --save audio https://youtu.be/a"
: > "$log"; GAMEN_YTFZF="$fake/yt-fzf" bash bin/gamen hozon audio "https://youtu.be/a" "曲" flac > /dev/null 2>&1
check "選んだ形式を yt-fzf に渡す" "yt-fzf --save audio https://youtu.be/a flac"
check "形式も知らせる" "termux-toast 音声の保存を始めました（flac）"
check "保存できたら通知でファイル名を知らせる" "--title 音声を保存しました --content 曲.m4a"
: > "$log"; FAKE_YT_RC=3 GAMEN_YTFZF="$fake/yt-fzf" bash bin/gamen hozon video "https://youtu.be/a" "曲" > /dev/null 2>&1
check "同じ名前のファイルがあれば知らせる" "--title 同じ名前のファイルがもうあります --content 曲"
: > "$log"; FAKE_YT_RC=1 GAMEN_YTFZF="$fake/yt-fzf" bash bin/gamen hozon video "https://youtu.be/a" "曲" > /dev/null 2>&1
check "保存できなければ知らせる" "--title 動画を保存できませんでした --content 曲 / ERROR: Unable to download"
: > "$log"; GAMEN_YTFZF="$fake/yt-fzf" bash bin/gamen kiku "https://youtu.be/a" > /dev/null 2>&1
check "聞く前に、いま鳴っている音を止める" "pkill mpv"
check "聞くときはリモコンを出す" "termux-notification --id termux-asobi-rimokon"
check "音だけ再生は yt-fzf に任せる" "yt-fzf --listen https://youtu.be/a"

echo "settei（install.sh の設定づくり）"
h=$(mktemp -d)
HOME=$h PREFIX=/p XDG_CONFIG_HOME= bash lib/settei.sh > /dev/null
HOME=$h PREFIX=/p XDG_CONFIG_HOME= bash lib/settei.sh > /dev/null
if [ "$(grep -c '^input-ipc-server=~~/socket$' "$h/.config/mpv/mpv.conf")" = 1 ]; then
    pass "mpv の設定を 1 回だけ足す"; else fail "mpv の設定: $(cat "$h/.config/mpv/mpv.conf")"; fi
for b in yt-fzf "yt-fzf 画面" tasks/振ったら止める tasks/電池見張り tasks/見張りをやめる tasks/リモコンを出す; do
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
