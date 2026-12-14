#!/usr/bin/env bash
# install.sh から呼ばれる設定づくり（何回やってもよい）
#   1. mpv に「外から命令を受け付ける口（ソケット）」を付ける（rimokon 用）
#   2. Termux:Widget のボタン（ホーム画面から動かすスクリプト）を作る
#
# ボタンの置き場所:
#   ~/.shortcuts/        押すと Termux の画面が開いて動く
#   ~/.shortcuts/tasks/  押すと画面を開かずに裏で動く

set -e
here=$(cd "$(dirname "$0")/.." && pwd)
bin="$here/bin"
bash_path="${PREFIX:-/data/data/com.termux/files/usr}/bin/bash"

# 1. mpv の設定
mpvdir="${XDG_CONFIG_HOME:-$HOME/.config}/mpv"
mkdir -p "$mpvdir"
if grep -q '^input-ipc-server=' "$mpvdir/mpv.conf" 2>/dev/null; then
    echo "mpv の設定: input-ipc-server はもう書かれているので、そのままにします"
else
    {
        echo "# termux-asobi の rimokon（通知のリモコン）用"
        echo "input-ipc-server=~~/socket"
    } >> "$mpvdir/mpv.conf"
    echo "mpv の設定: 通知のリモコン用の 1 行を足しました"
fi

# 2. ホーム画面のボタン
# ボタンから動くときは Termux の手助け（termux-exec）が無く、bin/ の道具の 1 行目
# （#!/usr/bin/env bash）が使えない。そのため bash の場所を名指しして呼ぶ。
botan() {   # botan <置き場所> <ボタンの名前> <中身>
    printf '#!%s\n# termux-asobi のボタン（bash install.sh で作り直されます）\n%s\n' \
        "$bash_path" "$3" > "$1/$2"
    chmod 700 "$1/$2"
}

mkdir -p "$HOME/.shortcuts/tasks"
chmod 700 "$HOME/.shortcuts" "$HOME/.shortcuts/tasks"

botan "$HOME/.shortcuts" "yt-fzf" "\"$bash_path\" \"$bin/rimokon\"
exec yt-fzf"
botan "$HOME/.shortcuts/tasks" "振ったら止める" "\"$bash_path\" \"$bin/mihari\" furu"
botan "$HOME/.shortcuts/tasks" "電池見張り" "\"$bash_path\" \"$bin/mihari\" denchi"
botan "$HOME/.shortcuts/tasks" "見張りをやめる" "\"$bash_path\" \"$bin/mihari\" yame"
botan "$HOME/.shortcuts/tasks" "リモコンを出す" "\"$bash_path\" \"$bin/rimokon\""

echo "ホーム画面のボタン: 5 つ作りました"
