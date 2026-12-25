# termux-asobi

Android の Termux で、Termux:API を使ってスマホの機能を bash から動かす道具集。持ち主は yannsi。

## 決めごと

- 説明・メッセージ・コメントはやさしい日本語。専門用語には一言説明を付ける
- 道具は `bin/` に置く（拡張子なし、実行権限あり、`#!/usr/bin/env bash`）。install.sh が `bin/` を PATH に足すので、追加は git pull だけで届く
- 変更はブランチで作り、`bash tests/unit.sh` を通してから、main に入れる前に持ち主に確認する
- スマホで打つコマンドは 1 行ずつ、短く書く（長いスクリプトの貼り付けをさせない）
- 文字やスペースは半角で打つよう案内する（全角スペースで command not found になったことがある）

- ボタンと mpv の設定は `lib/settei.sh`（install.sh から呼ぶ、何回やってもよい）。ボタンや通知から動くときは `.bashrc` が読まれず `bin/` が PATH に無いので、絶対パス（realpath）で呼ぶ
- ボタン・通知のボタン・裏で動かすときは、termux-exec（`/usr/bin/env` などの道を通す手助け）が効かず、`#!/usr/bin/env bash` の道具は何も言わずに動かない（2026-12-14 にウィジェットの yt-fzf ボタンでリモコンが出なかった原因）。`bin/` の道具は必ず bash を名指しして呼ぶ（ボタンは `$PREFIX/bin/bash`、道具の中からは `$BASH`）

## 仕組み

- `rimokon`: mpv.conf の `input-ipc-server=~~/socket`（~/.config/mpv/socket）に socat で JSON の命令を送る。止めるのは furu と同じ `pkill mpv`
- `mihari`: `setsid nohup` で裏で動かし、`pgrep -f "$here/<道具>"` で動いているかを見る。始めるとき `termux-wake-lock`、やめるとき `termux-wake-unlock`
  - denchi だけは wake-lock を使わず（見張り自体が電池を使うため）、`termux-job-scheduler` で約 15 分ごとに `~/.termux-asobi/denchi-job` → `denchi ikkai 基準` を動かす。`--battery-not-low false --network none` は必ず付ける（既定だと、電池が少ないとき・ネットが無いときに動かない）。頼めなかったときだけ、今までどおり裏で動かす
- `kyouyuu`: Termux は「共有」で届いた URL を `~/bin/termux-url-opener` に渡す。settei.sh がこれを作り（目印の行が無い自作のものは上書きしない）、中で `kyouyuu` を bash 名指しで呼ぶ。kyouyuu は最初の http(s) の URL を取り出し、rimokon を出してから `$PREFIX/bin/yt-fzf URL`（yt-fzf 1.6.0〜）を bash 名指しで開く
- `gamen`: Termux:GUI（F-Droid のアプリ）と termux-gui-bash（pkg）で画面を出す。tgui-bash の中で動いていなければ（`tgc_activity_tid` が無ければ）`exec bash $PREFIX/bin/tgui-bash 自分` で動かし直す。検索・再生・保存は yt-fzf の `--search` / `--listen` / `--save` に任せる（形式・画質を渡すので 1.8.0〜）。保存は「保存…」→ 形式・画質の窓 → `gamen hozon 種類 URL 題名 形式`。聞く・保存は `gamen kiku` / `gamen hozon` を setsid nohup で裏に回す（画面とのつなぎ口の fd は子に渡さない）。テストは偽物の tgui-bash（本物と同じく coproc でやりとりし、FAKE_EVENTS の「click 文字」で押したことにする）で動かす
- 【重要】Termux:GUI の返事は子のシェル（`$( )` や `|` の中）で読まない。スマホの bash では読み口の fd が使えず `read: 63: invalid file descriptor` になり、返事の順番がずれる（2026-12-14、検索ボタンが効かなかった原因）。部品は `tsukuru 変数 tg_create_… …`、画面は `hiraku`、文字は `yomu` で作る・読む。偽物の tgui-bash は子のシェルで読むと log に「子のシェルで読んだ」と書き、テストが落ちる
- Termux:Widget: `~/.shortcuts/` は画面が開く、`~/.shortcuts/tasks/` は裏で動く。1 行目は `$PREFIX/bin/bash` の絶対パス
- tests/unit.sh は mpv と socat があれば本物の mpv でも rimokon を試す（GitHub の自動チェックでは入れている）

## 端末（2026-12 時点）

- Samsung の Android。Termux と Termux:API は F-Droid から
- 加速度センサーの名前は「LSM6DSL Accelerometer」（`-s Accelerometer` で 1 つだけ選ばれる）
- 置いたときの揺れの強さは約 9（重力の分）

## 関連

- yt-fzf（yannsi/yt-fzf-sh）: Termux では mpv で音だけ再生する。mpv が SIGTERM で終わると終了コード 4 になり、yt-fzf はそれを普通の終了として扱う。`furu` はこれを利用して `pkill mpv` で止めている
