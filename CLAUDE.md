# termux-asobi

Android の Termux で、Termux:API を使ってスマホの機能を bash から動かす道具集。持ち主は yannsi。

## 決めごと

- 説明・メッセージ・コメントはやさしい日本語。専門用語には一言説明を付ける
- 道具は `bin/` に置く（拡張子なし、実行権限あり、`#!/usr/bin/env bash`）。install.sh が `bin/` を PATH に足すので、追加は git pull だけで届く
- 変更はブランチで作り、`bash tests/unit.sh` を通してから、main に入れる前に持ち主に確認する
- スマホで打つコマンドは 1 行ずつ、短く書く（長いスクリプトの貼り付けをさせない）
- 文字やスペースは半角で打つよう案内する（全角スペースで command not found になったことがある）

## 端末（2026-12 時点）

- Samsung の Android。Termux と Termux:API は F-Droid から
- 加速度センサーの名前は「LSM6DSL Accelerometer」（`-s Accelerometer` で 1 つだけ選ばれる）
- 置いたときの揺れの強さは約 9（重力の分）

## 関連

- yt-fzf（yannsi/yt-fzf-sh）: Termux では mpv で音だけ再生する。mpv が SIGTERM で終わると終了コード 4 になり、yt-fzf はそれを普通の終了として扱う。`furu` はこれを利用して `pkill mpv` で止めている
