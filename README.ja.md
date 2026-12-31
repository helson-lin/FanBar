<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/banners/fanbar-readme-banner-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/banners/fanbar-readme-banner-light.png">
  <img src="docs/banners/fanbar-readme-banner-light.png" alt="FanBar — 無料・オープンソースのネイティブ macOS ファン制御ツール" width="100%">
</picture>

# FanBar

> 温度を確認し、必要なときだけファンの冷却を管理できる、ネイティブな macOS メニューバーユーティリティ。

<p align="center">
  <a href="README.md">English</a> ·
  <a href="README.zh-CN.md">简体中文</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ja.md"><strong>日本語</strong></a> ·
  <a href="README.ru.md">Русский</a> ·
  <a href="README.fr.md">Français</a> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.de.md">Deutsch</a>
</p>

<p align="center">
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="License: GPL-3.0">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases/latest">
    <img src="https://img.shields.io/github/v/release/helson-lin/FanBar?color=brightgreen" alt="release">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases">
    <img src="https://img.shields.io/github/downloads/helson-lin/FanBar/total?color=blue" alt="downloads">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases">
    <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fhelson-lin%2FFanBar%2Fbadges%2Fdmg-downloads.json" alt="DMG ダウンロード数" title="アップデートを含む、全リリースの DMG の累計ダウンロード数（毎日更新）。">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/stargazers">
    <img src="https://img.shields.io/github/stars/helson-lin/FanBar?color=yellow" alt="stars">
  </a><!--
  --><a href="#-apple-署名証明書の寄付進捗">
    <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fhelson-lin%2FFanBar%2Fbadges%2Fsigning-fund.json" alt="Apple 署名証明書の進捗" title="Apple Developer 署名証明書（年額 $99）の更新向け寄付進捗。badges ブランチから自動同期されます。">
  </a>
</p>

<p align="center">
  <a href="#-スクリーンショット">スクリーンショット</a> •
  <a href="#-主な機能">主な機能</a> •
  <a href="#️-ダウンロード">ダウンロード</a> •
  <a href="#-使い方">使い方</a> •
  <a href="#️-ビルドと実行">ビルド</a> •
  <a href="#️-アーキテクチャ">アーキテクチャ</a> •
  <a href="#-継続的インテグレーションとリリース">リリース</a> •
  <a href="#-問題の報告">問題の報告</a> •
  <a href="#-apple-署名証明書の寄付進捗">支援</a>
</p>

</div>

FanBar は macOS 11 Big Sur 以降に対応し、Apple Silicon Mac と、AppleSMC から読み取れるファンのデータを提供する Intel Mac で動作します。普段は macOS の自動管理で安全かつ静かに使え、署名済みの制御サービスを承認したときだけ手動制御が利用できます。

## 📸 スクリーンショット

ライトモードとダークモードの日本語インターフェイスです。**設定 → 一般 → 表示言語** から、再起動せずに英語、簡体字中国語、繁体字中国語、ロシア語、フランス語、韓国語、ドイツ語に切り替えられます。

<table>
  <tr>
    <th>ライト</th>
    <th>ダーク</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-menu-light-ja.png" alt="FanBar のメニューバーポップオーバー（日本語） (ライト)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-menu-dark-ja.png" alt="FanBar のメニューバーポップオーバー（日本語） (ダーク)" width="100%"></td>
  </tr>
</table>

ファンが2基ある Mac では、各ファンの回転数・状態・範囲が横に並んで表示されます。下の画像は「バランス」で動作中の MacBook Pro（M2 Max）です。

<table>
  <tr>
    <th>ライト</th>
    <th>ダーク</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-menu-dual-fan-light-ja.png" alt="FanBar 日本語メニューバーパネル（ファン2基の MacBook Pro） (ライト)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-menu-dual-fan-dark-ja.png" alt="FanBar 日本語メニューバーパネル（ファン2基の MacBook Pro） (ダーク)" width="100%"></td>
  </tr>
</table>

「冷却」タブでは、パネルの各プリセットに専用の温度→回転数カーブを編集できます。

<table>
  <tr>
    <th>ライト</th>
    <th>ダーク</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-cooling-light-ja.png" alt="FanBar の冷却設定（日本語） (ライト)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-cooling-dark-ja.png" alt="FanBar の冷却設定（日本語） (ダーク)" width="100%"></td>
  </tr>
</table>

「外観」では、メニューバーのアイコンと表示内容を選び、メニューバーを模したプレビューでその場で確認できます。

<table>
  <tr>
    <th>ライト</th>
    <th>ダーク</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-appearance-light-ja.png" alt="FanBar の外観設定（日本語） (ライト)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-appearance-dark-ja.png" alt="FanBar の外観設定（日本語） (ダーク)" width="100%"></td>
  </tr>
</table>

「一般」では、この Mac の互換性、制御サービスの状態、自動復帰、高温通知、表示言語、ログイン項目、アップデート、コマンドラインツールと Raycast を確認・設定できます。「ログ」では温度とファン回転数を CSV に記録できます。長い設定ページはスクロールできます。

<table>
  <tr>
    <th>ライト</th>
    <th>ダーク</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-general-light-ja.png" alt="FanBar の一般設定（日本語） (ライト)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-general-dark-ja.png" alt="FanBar の一般設定（日本語） (ダーク)" width="100%"></td>
  </tr>
</table>

## ✨ 主な機能

- **状態をひと目で確認** — メニューバーにアイコン、CPU 温度、ファンの平均回転数、またはその組み合わせを表示します。組み合わせは横並びのほか、2 段に重ねてメニューバーの幅を節約することもできます。
- **メニューバーアイコン** — 渦巻き、リング、ボールド、プロペラ、ファン、ガード、アウトライン、またはアイコンを隠して読み取り値だけを表示する「なし」から選べます。描かれるアイコンはシステムのアイコンと見た目の大きさがそろうよう調整済みで、FanBar がファンを制御している間は中心が塗りつぶされます。描かれたアイコンはファンの回転に合わせて回り、ファンが止まるとゆっくり停止します。**設定 → 外観** でオフにすると、アイコンが静止して CPU 使用率を少し抑えられます。
- **デスクトップウィジェット** — macOS 14 以降では、FanBar をデスクトップに追加して、平均回転数、ファンごとの回転数、CPU 温度、制御モードを確認できます。WidgetKit の更新はシステムが決めるため、秒単位ではありません。
- **リアルタイムの可視化** — ファンごとに回転数と回転域を先頭に表示し、0 から最大値までのメーターで示します。コンパクトなグリッドで CPU、GPU、メモリ、ディスクの使用状況を程度に応じて緑・オレンジ・赤で表示し、ディスクは空き容量で判断します。CPU/GPU の温度に加え、Mac が対応していれば SSD とバッテリーの温度も表示し、直近 10 分間のグラフも備えています。
- **複数の冷却モード** — macOS の自動制御に戻す、目標回転数を指定する、またはパネルプリセット（静音、バランス、高性能、最大）を選べます。
- **スマートな温度カーブ** — パネルの各プリセットに専用のカーブがあり、チップの温度に応じてファンの出力をなめらかに調整します。
- **温度ソースを選択可能** — カーブ制御に CPU、GPU、SSD のいずれかの温度を使えます。センサーを利用できない場合は、既存の安全なフォールバックが働きます。
- **高温通知** — CPU または GPU が設定した温度（60〜105°C / 140〜221°F、初期値 90°C / 194°F）に達したときに macOS の通知を受け取れます（オプトイン）。高温状態 1 回につき通知は 1 回で、温度が下がると再び通知できる状態に戻ります。通知音を選ぶと、通知音がオフでも集中モード中でも再生されます。高温時はパネルからワンクリックで最大冷却に切り替えられます。
- **コマンドラインと Raycast** — `fanbar` コマンドラインツールで、ターミナルやスクリプトから状態と温度の確認、プリセットの切り替え、固定回転数の設定、macOS への制御の返却ができます。`--json` 出力で自動化にも使えます。**設定 → 一般 → コマンドラインと自動化** からインストールでき、同じ場所で Raycast のスクリプトコマンドも設定できます。
- **CSV ログ** — CPU、GPU、SSD、バッテリーの温度、ファン回転数、制御モードを 2〜60 秒ごとに `~/Library/Application Support/FanBar/Logs` の CSV ファイルに記録します。新しいファイルは起動時、毎日 0 時、または作成しないから選べます。
- **安全なフォールバック** — 目標回転数は各ファンが報告するハードウェアの範囲内に制限されます。終了時、接続の切断時、サービスの障害時には、macOS の自動制御に戻すよう試みます。
- **ネイティブな承認フロー** — 初回起動時に制御サービスが必要な理由を説明し、macOS の該当する設定画面を開きます。
- **8 つの言語** — English、简体中文、繁體中文（汎用・台湾）、日本語、Русский、Français、한국어、Deutsch に対応し、システムの言語に合わせることもできます。
- **温度の単位（°C / °F）** — **設定 → 一般** で macOS のシステム設定に自動追従するか、摂氏・華氏を選択できます。メニューバー、パネル、グラフ、カーブエディタ、通知、ウィジェット、CLI に即座に反映されます。

## ⬇️ ダウンロード

公証済みの最新ビルドは [GitHub Releases](https://github.com/helson-lin/FanBar/releases/latest) にあります。

| チップ | ファイル |
|:--|:--|
| Apple Silicon | `FanBar-<version>-arm64.dmg` |
| Intel | `FanBar-<version>-x86_64.dmg` |
| Universal（Intel での Sparkle のアップデートで使用） | `FanBar-<version>.dmg` |

### Homebrew でインストール

[Homebrew](https://brew.sh) をインストール済みであれば、次のコマンドを実行します。

```sh
brew install --cask fanbar
```

Cask は、Apple Silicon と Intel の両方に対応した署名・公証済みのユニバーサル App を
`/Applications` にインストールします。FanBar を起動し、制御サービスを承認するとファンを
制御できるようになります。FanBar を手動でインストール済みの場合は、FanBar を終了し、既存の
`/Applications/FanBar.app` をゴミ箱に入れてから Homebrew でインストールしてください。

FanBar は Sparkle で自動的にアップデートできます。Homebrew で明示的にアップグレードするには:

```sh
brew update
brew upgrade --cask fanbar
```

アンインストールするには、先に FanBar を終了してから次を実行します。

```sh
brew uninstall --cask fanbar
```

`--zap` を付けると、保存された環境設定とキャッシュも削除されます。ファン制御サービスを
停止するため、Homebrew が管理者パスワードを求める場合があります。

### 動作環境

- macOS 11 Big Sur 以降
- AppleSMC からファンのデータを取得できる Mac
- ローカルでビルドする場合は Xcode 26 と Swift 6

> [!WARNING]
> AppleSMC は公開されていないハードウェアインターフェイスです。ファンの回転数を下げると温度が上がることがあり、高い回転数を続けると騒音、消費電力、機械的な摩耗が増えることがあります。トレードオフを理解したうえで手動制御を使い、普段は「自動」またはスマート冷却をおすすめします。

## 🚀 使い方

1. FanBar を起動し、メニューバーで現在の温度とファンの回転数を確認します。
2. ファンを制御するには、ファン制御を有効にし、macOS の承認の案内に従います。
3. ポップオーバーからパネルプリセットまたは固定回転数を選びます。「自動」を選べば、いつでも macOS に制御を戻せます。

固定回転数とパネルプリセットは、15 分、30 分、または 1 時間後に macOS の制御へ自動的に戻すことができます。

macOS 14 以降では、通知センターのウィジェット編集画面を開き、**FanBar** を追加します。ウィジェットにはメインの App が最後に公開したスナップショットが表示されます。更新のタイミングは WidgetKit が決めるため、秒単位のデータが必要な場合はメニューバーのポップオーバーを使ってください。

### コマンドラインと Raycast

**設定 → 一般 → コマンドラインと自動化 → コマンドラインツール** で「インストール…」をクリックすると、`/usr/local/bin/fanbar` がアプリ内のツールにリンクされ、FanBar と一緒に更新されます。

```sh
fanbar status                  # モード、プリセット、ファン、温度
fanbar preset set performance
fanbar mode fixed 3000 --hold  # 変更するまで維持
fanbar mode auto               # macOS に制御を返す
```

ファンの制御元を確認できない場合、`status` と `temps` は終了コード 1 を返します。パネルを確認するか、`fanbar mode auto` で macOS への制御の返却を再試行してください。

`--hold` を付けない場合、設定の自動復帰時間が過ぎると macOS の制御に戻ります。`--json` を付けると機械可読な出力になります。FanBar が起動していなければコマンドがバックグラウンドで起動します。モードの切り替えには、承認済みのファン制御サービスが必要です。

Raycast では、Raycast Store から [FanBar 拡張機能](https://www.raycast.com/JarinHe/fanbar) をインストールできます。プリセット（カスタムを含む）の切り替え、固定回転数、自動制御への復帰、ファンの状態表示ができ、メニューバーに CPU 温度を常に表示することもできます。上記の `fanbar` ツールが必要です。

拡張機能を使わずにスクリプトコマンドを使う場合は、同じセクションの「Raycast で設定…」をクリックし、Raycast でスクリプトフォルダを一度だけ追加します（Settings → Extensions → **+** → Add Script Directory）。プリセットの切り替え、固定回転数、自動制御への復帰ができ、ルート検索で CPU・GPU・SSD の温度を確認できます。

詳しくは [docs/cli.md](docs/cli.md)（英語）を参照してください。

### 表示言語の変更

**設定 → 一般 → 表示言語** を開き、次から選びます。

- **System** — Mac の現在の言語に合わせます（簡体字中国語、繁体字中国語、日本語、ロシア語、フランス語、韓国語、ドイツ語。それ以外は英語）
- **English**
- **简体中文**
- **繁體中文**
- **繁體中文（台灣）**
- **日本語**
- **Русский**
- **Français**
- **한국어**
- **Deutsch**

この設定は、メニューバーのポップオーバー、設定ウインドウ、初回の案内、ステータスメッセージ、ヘルパーのエラー、デスクトップウィジェットに共通して適用されます。

## 📊 使用統計

FanBar は `update.getfanbar.com` 経由でアップデートを確認します。このサーバーは GitHub の appcast へ転送し、アップデート確認を匿名でカウントします。既定では、日ごと・アプリのバージョンごとの確認回数だけを数えます。オプトインした場合（既定はオフ、確認は一度だけ）は、週に一度、インストールした週、Mac のモデル、macOS のメジャーバージョン、チップのアーキテクチャ、そして Cloudflare がリクエストから判定した国も送信します。IP アドレス、デバイス ID、シリアル番号、App 名は保存されず、件数が 5 未満のグループは公開されません。集計は [getfanbar.com/stats](https://getfanbar.com/stats) で確認できます。設定の「自動アップデート」の下でいつでもオフにでき、自動アップデート確認をオフにすると自動のカウントも止まります。詳細は [PRIVACY.md](services/update/PRIVACY.md) を参照してください。

## 🤝 コミュニティ

[貢献ガイド](CONTRIBUTING.md) · [行動規範](CODE_OF_CONDUCT.md) · [サポート](SUPPORT.md) · [セキュリティポリシー](SECURITY.md)

脆弱性が疑われる場合は、セキュリティポリシーの非公開窓口へ報告してください。通常の不具合、機能要望、使い方の質問は、以下の公開 Issue フォームを利用できます。

## 🐛 問題の報告

報告する前に、[既存の Issue](https://github.com/helson-lin/FanBar/issues) を検索してください。そのうえで、不具合、機能の要望、使い方の質問に応じて [Issue フォーム](https://github.com/helson-lin/FanBar/issues/new/choose) を選んでください。不具合の報告には、FanBar のバージョン、macOS のバージョン、Mac のモデル、再現手順を含めてください。スクリーンショットやログからは個人情報を削除してください。

## 🛠️ ビルドと実行

リポジトリをクローンし、ローカル用の App バンドルをビルドします。

```sh
zsh scripts/generate-icons.sh
FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
open dist/FanBar.app
```

`FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=-` はビルド検証専用のアドホック署名パッケージを作成します。特権ヘルパーを認証できないため、ファン制御のテストや配布には実際の署名 ID を使用してください。準備と検証の手順は[貢献ガイド](CONTRIBUTING.md)を参照してください。

### ローカルで DMG を作成

```sh
FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/build-dmg.sh
```

デフォルトの出力先は `dist/FanBar-<version>.dmg` です。特定のアーキテクチャ向けにビルドするには:

```sh
FANBAR_ARCHS=arm64 FANBAR_APP_OUTPUT=dist/FanBar-arm64.app \
  FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
FANBAR_SIGN_IDENTITY=- FANBAR_DMG_OUTPUT=dist/FanBar-arm64.dmg zsh scripts/build-dmg.sh dist/FanBar-arm64.app

FANBAR_ARCHS=x86_64 FANBAR_APP_OUTPUT=dist/FanBar-x86_64.app \
  FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
FANBAR_SIGN_IDENTITY=- FANBAR_DMG_OUTPUT=dist/FanBar-x86_64.dmg zsh scripts/build-dmg.sh dist/FanBar-x86_64.app
```

DMG の署名、アーキテクチャ、インストール構成は次のコマンドで検証できます。

```sh
zsh scripts/test-dmg.sh dist/FanBar-0.6.3.dmg
```

## 🏗️ アーキテクチャ

FanBar は UI と特権が必要な書き込みを分離しています。

```text
FanBar.app → privileged XPC → FanBarHelper (root) → AppleSMC
```

ヘルパーは任意の SMC 書き込みを公開しません。対応するのは、ファンの読み取り、範囲内での目標値／プリセット／比率の設定、自動制御への復帰のみです。macOS 13 以降は `SMAppService` を使い、macOS 11–12 では互換性のある launchd 登録を使います。

## 📦 継続的インテグレーションとリリース

FanBar はオンラインアップデートに Sparkle 2 を使用しています。安定版のフィードは、最新の
GitHub Release にある `appcast.xml` です。すべてのアップデートは、Developer ID、公証、
FanBar 独自の EdDSA 署名の検証に合格する必要があります。

リリース用の Mac で、Apple の公証用認証情報を一度だけ保存します。

```sh
xcrun notarytool store-credentials FanBar-notary \
  --apple-id "あなたの Apple ID" \
  --team-id "64S5F787T9"
```

更新した `CFBundleShortVersionString` と、増やした `CFBundleVersion` を `main` にコミットしたら、
ローカルで公開します。

```sh
gh auth login -h github.com
FANBAR_NOTARY_PROFILE=FanBar-notary zsh scripts/release-local.sh
```

ローカルのリリースコマンドには、クリーンな `main` のチェックアウトが必要です。universal2 の
ビルド、`arm64` と `x86_64` の個別の DMG、署名、公証、DMG の検証、チェックサム、署名済みの
appcast、Git タグ、GitHub Release へのアップロードを行います。既存のリリースはデフォルトで
保持されます。`--replace-assets` は意図的にやり直す場合にのみ使ってください。

Sparkle の秘密鍵は、ログインキーチェーンの `FanBar` アカウントに保存されています。
インストール済みのクライアントが同じ公開鍵を信頼し続ける必要があるため、最初のリリース後は
再生成しないでください。CI でリリースする場合は、書き出した秘密鍵を GitHub Actions の
シークレット `SPARKLE_PRIVATE_KEY` にも登録する必要があります。

GitHub Actions は、プッシュとプルリクエストのたびに universal2 ビルドを検証します。
デフォルトはローカルでの公開です。タグをきっかけに CI で公開するには、リポジトリ変数
`FANBAR_PUBLISH_FROM_CI=true` を設定し、`SPARKLE_PRIVATE_KEY` などのリリース用シークレットを
構成します。ローカルのリリースコマンドを使っている間は、CI での公開を有効にしないでください。

CI での公開が有効な場合は、App のバージョンに一致するタグをプッシュします。

```sh
git tag -a v0.6.3 -m "FanBar 0.6.3"
git push origin v0.6.3
```

### Homebrew cask の更新

CI がリリースを公開すると、`macos-release.yml` の `homebrew` ジョブが cask をそのバージョンに固定し、
`chore/homebrew-cask-<version>` の PR を作成します。チェックが通ったらマージしてください。
ローカルで公開した場合や別のタグに固定する場合は、スクリプトを実行して cask の変更を PR として提出します。

```sh
python3 scripts/update-homebrew-cask.py          # 最新の安定版
# または: python3 scripts/update-homebrew-cask.py v0.6.3
```

このスクリプトには Python 3 と、認証済みの `gh` CLI が必要です。ドラフト、プレリリース、
ユニバーサル DMG がないリリースは受け付けません。`Casks/fanbar.rb` を `main` にマージすると、
`brew update` で新しいバージョンを入手できるようになります。Homebrew の CI ワークフローは、
cask のスタイル、ダウンロードのチェックサム、インストール、削除を検査します。

## ⭐ Star の推移

<div align="center">

[![Star History Chart](https://api.star-history.com/svg?repos=helson-lin/FanBar&type=Date)](https://star-history.com/#helson-lin/FanBar&Date)

</div>

## 💛 Apple 署名証明書の寄付進捗

FanBar はアカウント不要・サブスクリプションなし・広告なしの無料オープンソースアプリです。公式の署名・公証済みビルドの配布や、ファン制御を担う特権ヘルパーの認証には Apple Developer Program（年額 $99）が必要です。

<div align="center">
  <a href="https://checkout.dodopayments.com/buy/pdt_0NqThcy5f4slzzZQspCty?quantity=1">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-ja-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-ja-light.svg">
      <img src="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-ja-light.svg" alt="Apple Developer 署名証明書の寄付進捗" width="680">
    </picture>
  </a>
</div>

<p align="center">
  <a href="https://checkout.dodopayments.com/buy/pdt_0NqThcy5f4slzzZQspCty?quantity=1"><strong>Apple 署名証明書の更新を支援する →</strong></a>
</p>

<sub>ご支援は完全に任意です。FanBar は今後も無料・オープンソースであり続けます。進捗は決済手数料を差し引いた実際の受取純額で集計し、年額 $99 の Apple Developer 署名証明書の更新費用のみに充当します（余剰分は翌年以降の更新に繰り越します）。データとカードは <a href="https://github.com/helson-lin/FanBar/tree/badges"><code>badges</code></a> ブランチから自動同期されます。</sub>

**ご支援いただいた皆さま：** Aiden Wong、Jeffrey Schumann、zhengyafan

## 🧩 開発者のほかのアプリ

- **[Framecho](https://getframecho.com/?utm_source=github&utm_medium=referral&utm_campaign=fanbar_readme)** — macOS 向けのネイティブなスクリーンショット・画面収録・動画編集アプリ。ローカル優先で、基本機能は無料です。

## 🙏 謝辞とライセンス

Copyright © 2024–2026 Jarin He. FanBar のソースコードは [GNU General Public License v3.0](LICENSE) のもとで提供されています。

GPL-3.0 に従う限り、FanBar を使用、改変、再配布できます（商用利用を含む）。著作権表示とライセンス表示を残し、改変版を配布する場合はそのソースコードを同じライセンスで公開してください。

**名称とアイコンは対象外です。**「FanBar」という名称と FanBar のアイコン／ロゴは GPL-3.0 の対象ではありません。改変版を配布する場合は、公式の FanBar と混同されないよう、名称を変更しアイコンを差し替えてください。

**「FanBar Pro」とは無関係です。** 最近「FanBar Pro」という製品が公開されましたが、本プロジェクトおよび作者（Jarin He）とは一切関係なく、私は推奨・承認・審査を行っていません。公式の入手先は本リポジトリと [Releases](https://github.com/helson-lin/FanBar/releases) のみです。それ以外から入手したものは自己責任でご利用ください。

Apple Silicon の制御手順は、MIT ライセンスの [`agoodkind/macos-smc-fan`](https://github.com/agoodkind/macos-smc-fan) を参考にしています。サードパーティの帰属表示の全文は [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) を参照してください。

不具合を報告し、FanBar の改善に協力してくださった皆さんに感謝します。

<table>
  <tr>
    <td align="center">
      <img src="docs/contributors/qingcang.png" width="64" height="64" alt="倾藏さんのアバター"><br>
      <sub><b>倾藏</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/yisasayisa.png" width="64" height="64" alt="一撒撒一撒さんのアバター"><br>
      <sub><b>一撒撒一撒</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/taolela.png" width="64" height="64" alt="Taolelaさんのアバター"><br>
      <sub><b>Taolela</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/estelle00.png" width="64" height="64" alt="Estelle00さんのアバター"><br>
      <sub><b>Estelle00</b></sub>
    </td>
  </tr>
</table>

## 👥 コントリビューター

FanBar のコード、修正、翻訳に貢献してくださった皆さんに感謝します。

<!-- CONTRIBUTORS:START -->
<table>
  <tr>
    <td align="center">
      <a href="https://github.com/helson-lin">
        <img src="https://avatars.githubusercontent.com/u/84565447?v=4&amp;s=128" width="64" height="64" alt="helson-lin"><br>
        <sub><b>helson-lin</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/pincetgore">
        <img src="https://avatars.githubusercontent.com/u/24554759?v=4&amp;s=128" width="64" height="64" alt="pincetgore"><br>
        <sub><b>pincetgore</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/anaveto">
        <img src="https://avatars.githubusercontent.com/u/30415728?v=4&amp;s=128" width="64" height="64" alt="anaveto"><br>
        <sub><b>anaveto</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/mixsad">
        <img src="https://avatars.githubusercontent.com/u/41942771?v=4&amp;s=128" width="64" height="64" alt="mixsad"><br>
        <sub><b>mixsad</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/DingWeizhe">
        <img src="https://avatars.githubusercontent.com/u/6461899?v=4&amp;s=128" width="64" height="64" alt="DingWeizhe"><br>
        <sub><b>DingWeizhe</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/duc-mt">
        <img src="https://avatars.githubusercontent.com/u/88569156?v=4&amp;s=128" width="64" height="64" alt="duc-mt"><br>
        <sub><b>duc-mt</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/Hisn00w">
        <img src="https://avatars.githubusercontent.com/u/212549348?v=4&amp;s=128" width="64" height="64" alt="Hisn00w"><br>
        <sub><b>Hisn00w</b></sub>
      </a>
    </td>
  </tr>
  <tr>
    <td align="center">
      <a href="https://github.com/ivLis-Studio">
        <img src="https://avatars.githubusercontent.com/u/25863234?v=4&amp;s=128" width="64" height="64" alt="ivLis-Studio"><br>
        <sub><b>ivLis-Studio</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/mliemm">
        <img src="https://avatars.githubusercontent.com/u/57231635?v=4&amp;s=128" width="64" height="64" alt="mliemm"><br>
        <sub><b>mliemm</b></sub>
      </a>
    </td>
  </tr>
</table>
<!-- CONTRIBUTORS:END -->
