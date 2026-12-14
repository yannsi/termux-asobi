# termux-asobi

Android の Termux で、スマホの機能（電池・センサー・バイブ・声など）を bash から動かして遊ぶ道具箱です。

## 入れ方（最初に 1 回だけ）

スマホに F-Droid から **Termux** と **Termux:API** を入れておきます（入れる場所をそろえること）。
Termux で 1 行ずつ打ちます。

```
cd ~
git clone https://github.com/yannsi/termux-asobi
cd termux-asobi
bash install.sh
```

終わったら Termux を閉じて開き直します。

## 新しくするとき

```
cd ~/termux-asobi
git pull
```

## 道具

| 名前 | すること |
|---|---|
| `denchi` | 電池が 20% 以下になったら、震えて声で知らせる（`denchi 100` で試せる） |
| `furu` | スマホを強く振ったら、yt-fzf の再生（mpv）を止める |
| `furu miru` | 揺れの強さの数字を流して見る（`furu` の基準を決めるとき用） |

どれも Ctrl+C で終わります。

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
