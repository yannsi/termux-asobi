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
for c in termux-vibrate termux-tts-speak termux-toast; do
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

echo "共通"
for f in bin/* install.sh; do
    if bash -n "$f"; then pass "$f の書き方"; else fail "$f の書き方"; fi
done
for f in bin/*; do
    if [ -x "$f" ]; then pass "$f に実行権限"; else fail "$f に実行権限が無い"; fi
done

echo
echo "結果: OK $ok / NG $ng"
[ "$ng" -eq 0 ]
