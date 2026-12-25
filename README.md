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
| `gamen` | yt-fzf をボタンの画面で使う（検索 → 選ぶ → 聞く・保存）。下の「ボタンの画面」を参照 |
| `kyouyuu` | 共有された動画を yt-fzf で開く（ふだんは下の「共有」から自動で動く） |

`denchi` と `furu` は Ctrl+C で終わります。

`mihari denchi` は、Android の定期実行に頼んで約 15 分に 1 回だけ調べます。スマホをスリープさせたままにできるので、
見張りのために電池が減るのをおさえられます。使っていないスマホでは、Android が間隔をもっとあけることがあります。
スマホを再起動したら、もう一度始めてください。

## ホーム画面のボタン（Termux:Widget）

F-Droid から **Termux:Widget** を入れ、`bash install.sh` を打つと、ボタンが 6 つできます。
ホーム画面を長押し →「ウィジェット」→「Termux:Widget」を置くと、一覧から押せます。

| ボタン | すること | Termux の画面 |
|---|---|---|
| `yt-fzf` | 通知にリモコンを出して、yt-fzf を始める | 自動で開く |
| `yt-fzf 画面` | ボタンの画面（gamen）を開く | 開いてから、ボタンの画面が出る |
| `振ったら止める` | `mihari furu` | 開かない |
| `電池見張り` | `mihari denchi` | 開かない |
| `見張りをやめる` | `mihari yame` | 開かない |
| `リモコンを出す` | `rimokon` | 開かない |

通知のリモコンのボタンも、Termux の画面を開かずに動きます。
リモコンのために、install.sh が mpv の設定（`~/.config/mpv/mpv.conf`）に 1 行足します。

## ボタンの画面で yt-fzf を使う（gamen）

文字のメニューの代わりに、スマホらしいボタンの画面で yt-fzf を使えます。

準備（最初に 1 回だけ）:

1. F-Droid で **Termux:GUI** を入れる（Termux 本体と同じ F-Droid から）
2. `bash install.sh` を打つ（部品の termux-gui-bash も入ります）

使い方:

1. ホーム画面の `yt-fzf 画面` ボタンを押す（Termux で `gamen` と打ってもよい）
2. 上の欄に言葉を入れて「検索」を押す
3. 一覧から動画を押すと、小さな窓が開く

| 小さな窓のボタン | すること |
|---|---|
| 音だけ聞く | 裏で音だけ再生する（いま鳴っている音は止める）。通知にリモコンも出る |
| 音声を保存… | 形式（MP3 / M4A / BEST / WAV / FLAC）を選ぶと、裏で保存して、終わったら通知で知らせる |
| 動画を保存… | 画質（1080p / 720p / 最高画質）を選ぶと、裏で保存して、終わったら通知で知らせる |
| YouTube で見る | YouTube アプリで開く |

画面の「一時停止 / 再開」「止める」で、鳴っている音を操作できます。
保存先は yt-fzf の CONFIG で選んだフォルダです。時間指定・音量正規化・字幕を使いたいときは、いつもの yt-fzf を使います。
yt-fzf は 1.8.0 以上が要ります。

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
