# termux-asobi

Android の Termux で、スマホの機能（電池・センサー・バイブ・声など）を bash から動かして遊ぶ道具箱です。

## 入れ方（最初に 1 回だけ）

スマホに F-Droid から **Termux** と **Termux:API** を入れておきます（入れる場所をそろえること）。
Termux で 1 行ずつ打ちます。

```
cd ~
git clone -b main https://github.com/yannsi/termux-asobi
cd termux-asobi
bash install.sh
```

終わったら Termux を閉じて開き直します。

## 新しくするとき

```
cd ~/termux-asobi
git pull
```

道具が増えただけなら、これで使えます。ボタンや mpv の設定が変わったときは、続けて `bash install.sh` も打ちます。

## 道具

| 名前 | すること |
|---|---|
| `denchi` | 電池が 20% 以下になったら、震えて声で知らせる（`denchi 100` で試せる） |
| `furu` | スマホを強く振ったら、yt-fzf の再生（mpv）を止める |
| `furu miru` | 揺れの強さの数字を流して見る（`furu` の基準を決めるとき用） |
| `rimokon` | 通知に yt-fzf のリモコンを出す（一時停止/再開・止める・消す） |
| `mihari furu` / `mihari denchi` | 見張りを裏で始める（2 つ目の画面がいらない） |
| `mihari yame` | 裏の見張りを全部やめる。`mihari` だけなら、動いているかを表示 |
| `kyouyuu` | 共有された動画を yt-fzf で開く（ふだんは下の「共有」から自動で動く） |

`denchi` と `furu` は Ctrl+C で終わります。

## ホーム画面のボタン（Termux:Widget）

F-Droid から **Termux:Widget** を入れ、`bash install.sh` を打つと、ボタンが 5 つできます。
ホーム画面を長押し →「ウィジェット」→「Termux:Widget」を置くと、一覧から押せます。

| ボタン | すること | Termux の画面 |
|---|---|---|
| `yt-fzf` | 通知にリモコンを出して、yt-fzf を始める | 自動で開く |
| `振ったら止める` | `mihari furu` | 開かない |
| `電池見張り` | `mihari denchi` | 開かない |
| `見張りをやめる` | `mihari yame` | 開かない |
| `リモコンを出す` | `rimokon` | 開かない |

通知のリモコンのボタンも、Termux の画面を開かずに動きます。
リモコンのために、install.sh が mpv の設定（`~/.config/mpv/mpv.conf`）に 1 行足します。

## YouTube アプリの「共有」から yt-fzf を開く

`bash install.sh` を打つと、共有の受け口（`~/bin/termux-url-opener`）ができます。

1. YouTube アプリで動画を開き、「共有」を押す
2. 一覧から「Termux」を選ぶ
3. Termux が開き、その動画の yt-fzf の操作メニュー（再生・保存）が出る

保存が終わったら BACK でいつものメニューに戻ります。通知のリモコンも一緒に出ます。
yt-fzf は 1.6.0 以上が要ります（`cd ~/yt-fzf-sh` → `git pull` → `bash install.sh`）。
自分で作った `termux-url-opener` があるときは、上書きしません。

### furu の使い方

1. いつもどおり `yt-fzf` で音だけ再生を始める
2. 左端から横メニューを出して「NEW SESSION」で 2 つ目の画面を開く
3. 2 つ目の画面で `furu` と打つ
4. スマホを強く振ると、再生が止まって短く震える

歩いただけで止まるなら `furu 25` のように基準を大きく、止まりにくいなら小さくします。

### 画面を消しても動かしたいとき

Android が電池節約のために Termux を止めることがあります。先に `termux-wake-lock`、使い終わったら `termux-wake-unlock` を打ちます。

## テスト

パソコン（Linux）で、本物のスマホ部品の代わりに偽物を使って動きを確かめます。

```
bash tests/unit.sh
```
