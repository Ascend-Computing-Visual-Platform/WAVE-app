# HarmonyOS AppGallery リリース準備テスト記録

[English](../../../mobile-testing.md) · [简体中文](../../zh-CN/docs/mobile-testing.md) · [繁體中文](../../zh-TW/docs/mobile-testing.md) · **日本語** · [Français](../../fr/docs/mobile-testing.md) · [Español](../../es/docs/mobile-testing.md)

最新の 2.0.0 審査不合格の再現およびリリース検証については、[2026-11-19 修正記録](../../../release/appgallery-fixes-2026-11-19.md) を参照してください。以下の 2026-08-03 の内容は過去の記録であり、現行バージョンまたは本番署名済みパッケージの合格証跡として使用することはできません。

## 個人公開主体フォローアップ検証（2026-08-03）

- 隔離ブランチ：`codex/appgallery-personal-release`
- マージ後ベースライン：`origin/master@9f864c3`
- Bundle Name：`com.wavecloud.mobile`
- バージョン：`1.0.0 (1000000)`
- 新規未署名 debug HAP：829,179 bytes
- SHA-256：`03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383`
- デバイス：HarmonyOS 6.1.0.126(SP1DEVC00E120R4P11) Phone エミュレータ、x86_64

最終ビルドはアプリデータを消去せずに `hdc install -r` で上書きインストールしました。コールド起動時は `2026-08-03-v3` プライバシー同意画面で停止し、同意前に既存ログインセッションが復元されないことを確認しました。同画面からプライバシーポリシーおよび利用規約の両方が正常に開き、個人情報取扱者 `mratgnothing`、連絡先電話番号、および南京の連絡／登録住所が表示され、未記入のプレースホルダーはゼロでした。この時点で `CAMERA` 権限は `-1` のままであり、初回起動画面がカメラ認可をトリガーしていないことが確認できました。

「同意して続行」をタップした後にのみ既存ログインセッションが復元され、モバイルコンソールへ遷移しました。再度強制終了してコールド起動したところ、v3 同意状態と既存セッションがいずれも正常に復元されました。プロジェクトタブでは現在のワークスペースと 1 件のルートレベルプロジェクトがエラーなしで読み込まれました。カメラ画面へ遷移するとまずアップロード用途の説明が表示され、この時点で `CAMERA` は引き続き `-1` でした。「内容を理解してカメラ権限をリクエスト」をタップして初めて OS の権限ダイアログが表示されました。「許可しない」を選択すると「カメラ権限が拒否されました。コンソールの他の機能は引き続き利用できます」という案内とシステム設定変更後の再試行導線が表示され、権限は `-1` のままアプリもクラッシュしませんでした。

プロセスログにはアプリ固有のライフサイクルログ 2 件（`EntryAbility created` および `WAVE page loaded`）のみが記録され、トークン、パスワード、画像、または API ペイロード全量の漏洩はありませんでした。Home／再起動によるバックグラウンド・フォアグラウンド切替もクラッシュなく完了しました。システムログに現れた並行 QoS `errno=4` はエミュレータのシステムコンポーネント由来であり、アプリ障害ではありません。

CodeLinter は全 26 件の ArkTS ファイルおよびプロジェクト集計で `defects=[]` を返却し、Hypium／ArkTS 型チェックおよび debug HAP ビルドもすべて通過しました。厳格なリリースゲートは期待どおりブロックされ、コード外の外部ビルド入力は実運用の `WAVE_RELEASE_API_BASE_URL` とユーザー非公開の署名マテリアルのみであることを確認しました。

法務 HTML 文書 3 点はすべて実際の Chromium（390×844 ビューポート）でレンダリング検証を行いました。初回検査ではデフォルトのボックスモデルによる横方向オーバーフローを検出しましたが、`border-box` へ切り替えた後は 3 ページとも `clientWidth=390`、`scrollWidth=390`、`bodyWidth=390` となり横オーバーフローはゼロになりました。

本検証ではカメラ許可後の撮影、実画像推論、および実機 Phone デバイスマトリクスは実施しておらず、エミュレータ上の未署名 debug 結果をストア公開証跡とはみなしません。残る受け入れ検証には、到達可能な本番 HTTPS バックエンド、審査用アカウント、有効な非公開署名マテリアル、公開済みのプライバシー／規約 URL、および実機 Phone が引き続き必要です。

---

> 検証日：2026-08-03
>
> ブランチ：`release/appgallery-readiness`
>
> WAVE-app ベースライン：`origin/master`@`da822f9`、WAVE-cloud ベースライン：`origin/dev`@`c1db36a`

## 自動検証コマンド

```powershell
# HarmonyOS 純粋関数ユニットテスト
cd D:\GitHub\WAVE-app
./scripts/release/check-repository-static.ps1
./scripts/release/run-code-linter.ps1
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon

# 未署名 debug HAP
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon

# バックエンド全量リグレッション
cd D:\GitHub\WAVE-cloud
.\.venv\Scripts\python.exe -m pytest backend/tests -q -p no:cacheprovider

# 構文・パッチチェック
.\.venv\Scripts\python.exe -m compileall -q backend/app backend/tests
git diff --check
```

## 検証済み結果

| 対象範囲 | 結果 | 証跡／カバレッジ |
|---|---|---|
| ArkTS 厳格コンパイル | 合格 | HarmonyOS 6.1.1 API 24。Camera／Network／Asset Store／Image Kit の各経路がすべてコンパイル通過 |
| Release モードコンパイル | `BLOCKED` | 実運用の `WAVE_RELEASE_API_BASE_URL` 未指定。サンプルドメインで擬似合格させず、ラッパーの異常系テストで即時失敗することを確認 |
| Hypium | 12/12 合格 | OverlayMapper 6、DatasetCollectionService 3、プライバシーポリシーバージョン 1、インメモリセッション消去 1、機密エラーマスク 1 |
| Huawei CodeLinter | 合格 | 全 26 件の `entry/src/main/ets` ファイルおよびプロジェクト集計で `defects=[]` |
| 静的リリースゲート | `CODE_ONLY_PASS` | JSON/JSON5 38 件、Markdown 23 件。本番 URL および署名が未設定であることを明示警告 |
| OverlayMapper カバレッジ | lines 92.86%、functions 100%、branches 77.78% | `entry/.test/default/outputs/test/reports/inference/index.html`（テスト成果物は Git 管理外） |
| バックエンド全量 pytest | 596 passed、2 skipped | 終了コード 0、既存の依存関係 deprecation warnings 558 件、所要時間 314.10 秒 |
| 削除申請専用 pytest | 3/3 合格 | 認証、固定確認文字列、作成／照会／再利用／取り下げ、即時削除デフォルト無効 |
| Alembic マイグレーションテスト | 1 passed、2 skipped | SQLite のアップグレード／テーブル存在／ダウングレード通過。PostgreSQL／MySQL URL 未設定のためスキップ |
| 未署名 debug HAP | ビルド合格 | 829,179 bytes。Hvigor 警告は `signingConfig` 未設定の 1 件のみ |

最終的な未署名 HAP：

```text
entry\build\default\outputs\default\entry-default-unsigned.hap
SHA-256 03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383
```

## 手動／実機受け入れチェックリスト

以下の項目には有効な署名、実機 HarmonyOS Phone、到達可能な本番バックエンド、審査用アカウント、およびユーザー所有の ONNX モデルが必要です。ローカル環境では条件を満たしていないため、いずれも合格扱いとしていません：

- 署名済み HAP のインストール、起動、4 タブ小画面レイアウト、ダークモード、セーフエリア、およびバックグラウンド／フォアグラウンド切替時のクラッシュ検証；
- 実機 Phone での `CAMERA` 初回許可、拒否、恒久拒否後にシステム設定から再有効化する一連のフロー；
- 他アプリによるリアカメラ占有、システム割り込み、Surface 再生成、画面回転、および画面遷移；
- Phone から WAVE-cloud への LAN／HTTPS 接続、401、タイムアウト、キャンセル、オフラインサマリー、および手動リトライ；
- `PhotoViewPicker` 選択／キャンセル、20 MB 上限、JPEG 変換、書き込み可能データセットへのアップロード、および署名付きプレビュー URL；
- ユーザー所有の実 ONNX モデルがカメラ JPEG フレームに対してモデル固有の予測を返し、バウンディングボックスが Preview Surface と幾何学的に一致すること；
- 複数機種の Phone における 5/2/1/0.5 FPS、長辺 640px JPEG、単一インフライトのバックプレッシャー、RTT 輻輳スロットリング、メモリ、および発熱；
- release 署名、HTTPS 証明書チェーン、およびリリースパッケージ受け入れ検証。

## 証跡の解釈

Hvigor の成功は、現在の ArkTS コード、リソース、権限、およびプロジェクト構成がローカルの API 24 ツールチェーンで問題なくパッケージングできることを証明します。Hypium は、座標変換、URL 検証、ポリシーバージョン、セッション消去、およびエラーマスクの各純粋ロジックがローカルで合格することを証明します。CodeLinter は静的欠陥ゼロを確認しています。`pytest` はサーバー側の権限、バリデーション、べき等性、マイグレーション、および互換レスポンスがリグレッションを通過することを証明します。

これらの証跡は、署名済みインストール、Phone における Camera Kit ライフサイクル、実モバイルネットワーク、実際のクラウドトレーニング、実際の Provider 課金、または特定モデルの精度を証明するものでは**ありません**。キュー登録済み Job、見積もり、プレビュー、準備状況チェック、シミュレーション、および Mock 台帳エントリは、実実行クローズドループの証跡ではありません。
