#!/usr/bin/env bash
# termux-asobi を使えるようにする（最初に 1 回だけ）
#   bash install.sh
# このフォルダの bin を PATH（コマンドを探す場所）に足すので、
# あとは git pull するだけで新しい道具もそのまま使える。

set -e
here=$(cd "$(dirname "$0")" && pwd)

if [ -z "${TERMUX_VERSION:-}" ] && [ ! -d /data/data/com.termux ]; then
    echo "これは Android の Termux 用です。" >&2
    exit 1
fi

echo "必要な部品を入れます..."
pkg install -y termux-api jq procps socat termux-gui-bash

chmod +x "$here"/bin/*

line="export PATH=\"$here/bin:\$PATH\""
if ! grep -qF "$here/bin" ~/.bashrc 2>/dev/null; then
    echo "$line  # termux-asobi" >> ~/.bashrc
fi

bash "$here/lib/settei.sh"

echo
echo "できました。Termux をいったん閉じて開き直すと、次の名前で使えます。"
ls "$here/bin"
echo
echo "※ スマホに「Termux:API」アプリ（F-Droid）も入っている必要があります。"
echo "※ ホーム画面のボタンを使うときは「Termux:Widget」アプリ（F-Droid）も入れます。"
echo "※ gamen（yt-fzf のボタンの画面）を使うときは「Termux:GUI」アプリ（F-Droid）も入れます。"
echo "※ YouTube アプリの「共有」→「Termux」で yt-fzf が開きます（yt-fzf 1.6.0 以上）。"
