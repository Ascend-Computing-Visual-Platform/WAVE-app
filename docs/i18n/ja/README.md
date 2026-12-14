# WAVE App

[English](../../../README.md) · [简体中文](../zh-CN/README.md) · [繁體中文](../zh-TW/README.md) · **日本語** · [Français](../fr/README.md) · [Español](../es/README.md)

WAVE 向けの独立したネイティブ HarmonyOS Phone クライアントです。ArkTS、ArkUI、Stage/UIAbility、Navigation、Camera Kit、Asset Store Kit、Network Kit、Image Kit、OHPM、および Hvigor Wrapper で構築されており、Android 実装は含まれていません。バックエンドサービスは別リポジトリの [WAVE-cloud](https://github.com/Ascend-Computing-Visual-Platform/WAVE-cloud) によって提供されます。

## 実装済み機能

| 機能 | 実装境界 |
|---|---|
| ログインとセッション復元 | `/api/v1/auth/login` および `/auth/me` を実際に呼び出し。access token は Asset Store のみに保存し、パスワードはディスクに永続化しない |
| 4 タブコンソール | ホーム、プロジェクト、タスク、マイページ。ワークスペース切替、アクティビティフィード、オフラインサマリー、再同期に対応 |
| プロジェクトとタスク | サーバー上の実データであるルートレベルプロジェクト、データセット、バージョン、モデル、Job を読み取り。詳細にはメトリクス／loss／ログ／結果／アーティファクト／チェックポイントを含む |
| データセット画像収集 | ローカル画像を選択し、長辺 ≤1920 の JPEG に圧縮して二次確認後にユーザーが書き込み可能なデータセットへアップロード。現行の `preview_url` コントラクトに基づき最新画像を閲覧可能 |
| 6 ステップのトレーニングウィザード | サーバー側の実テンプレート／組み合わせおよびチェックポイントの許可リストを使用。validate／quote／preview を実行し、確認後にべき等で `queued` Job を作成 |
| Job 制御 | `pause`/`resume`/`retry`/`cancel` は固定スキーマのコントロールプレーン遷移。クラウド停止（cloud stop）には二次確認が必要であり、実際の結果は後続の Provider コールバックに依存 |
| Mock 台帳 | 整数セント単位、べき等キー、一意の ledger id、デフォルト無効。実際の決済や Provider へのチャージではない |
| カメラクラウド推論 | ユーザーがプロジェクト／プロジェクト内 ONNX モデルを選択。リアカメラプレビュー、長辺 ≤640 の JPEG、5/2/1/0.5 FPS（単一インフライトのバックプレッシャーおよび輻輳スロットリング対応）、実際の owner-scoped ONNX Runtime、検出枠（バウンディングボックス）オーバーレイ |
| セキュアネットワーク層 | Bearer／エンベロープ／ステータス／エラー／タイムアウト／キャンセルを一元管理。401 でセッションを消去し、非 DEBUG ビルドでは HTTPS を強制 |
| プライバシーとアカウント削除 | 初回起動時にローカルのプライバシーポリシー／利用規約を表示。同意前はトークン読み取り、ネットワーク通信、カメラ権限要求を一切行わない。同意撤回（ローカル認証情報／サマリーの消去）および監査可能なアカウント・データ削除申請の提出に対応 |

「テストを開始」は、WAVE バックエンドに監査可能な test-job 作成／実行コントラクトがまだ存在しないため、現在は無効化されています。`queued` 状態のトレーニング Job はキューに登録されたことのみを意味し、実際の実行には依然として Training Agent／Provider 層が必要です。

## UI とデモビルド

UI は `entry/src/main/ets/theme/WaveTheme.ets` の統一デザインシステムを採用しています（プライマリパレットは WAVE Logo のパープルグラデーションに由来）。機能紹介動画を録画する場合は `-p buildMode=demo` でビルドしてください。ネットワークリクエストは内蔵のデモクラウドが応答し、本番ビルドと同一の UI で動作します（release および debug ビルドでは無効）。詳細は [デモビルドおよび録画スクリプト](docs/demo-recording.md) を参照してください。

## クイックビルド

前提条件：DevEco Studio 6.1 および HarmonyOS API 24 SDK。DevEco Studio が `E:\DevEco Studio` にインストールされていない場合は、先に `DEVECO_STUDIO_HOME` を設定してください。

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

Pura 90 エミュレータでのビルド・インストール・起動（DevEco で Run をクリックする操作と同等）：

```powershell
.\scripts\run-on-emulator.ps1
```

未署名 debug HAP：`entry\build\default\outputs\default\entry-default-unsigned.hap`（署名設定を完了すると、同一ディレクトリに `entry-default-signed.hap` も出力されます）。

debug Phone での結合テスト時、ログイン画面の API アドレスはスマートフォンから到達可能な WAVE-cloud アドレスであり、かつ `/api/v1` を含んでいる必要があります。ループバックアドレスはバックエンドとクライアントが同一デバイス上で動作している場合にのみ有効です。release ビルドではカスタム API アドレス、Mock 書き込み、内部診断が非表示となり、デフォルトで `https://wave-acvp-cloud.site/api/v1` に接続します。上書きする場合は `WAVE_RELEASE_API_BASE_URL` を設定してください。`entry/hvigorfile.ts` が IDE ビルド・CLI ビルドの両方でビルド時にアドレスを検証・注入するため、`@param:` プレースホルダーを `buildProfileFields` に直接記述しないでください。

## AppGallery リリース準備

本リポジトリには Release 証明書、プロファイル、パスワード、審査用アカウント、および AGC 認証情報は一切保存しません。コード側のチェックは直接実行できます：

```powershell
./scripts/release/check-repository-static.ps1
./scripts/release/run-code-linter.ps1
```

公開主体が確認済みの本番 HTTPS バックエンドとローカルの DevEco Signing Config を設定した後、`scripts/release/build-release.ps1 -AssembleApp` を実行して署名済み APP のビルドと検証を行ってください。署名、実機テスト、公開 HTTPS バックエンド、法務／資格手続き、および AGC の手動手順がすべて完了するまで、パッケージを審査提出可能とみなしてはなりません。

## ドキュメント

- [API 監査](docs/mobile-api-audit.md)
- [アーキテクチャ](docs/mobile-architecture.md)
- [開発ガイド](docs/mobile-development.md)
- [デモビルドおよび録画スクリプト](docs/demo-recording.md)
- [テスト記録](docs/mobile-testing.md)
- [既知の制限事項](docs/mobile-known-limitations.md)
- [AppGallery リリースガイド](../../release/appgallery-release-guide.md)
- [厳格な手動作業手順](../../release/manual-actions.md)
- [リリースブロッカー](../../release/release-blockers.md)
- [プライバシーポリシー草案（zh-CN）](../../legal/privacy-policy-zh-CN.md)
- [利用規約草案（zh-CN）](../../legal/user-agreement-zh-CN.md)
- [データ削除ガイド草案（zh-CN）](../../legal/data-deletion-guide-zh-CN.md)

## 移行ノート

メインアプリケーションは WAVE-cloud モノレポの `mobile/harmony` から本リポジトリへ移行されました。元の WAVE Camera プロトタイプのコミット履歴および `prototype/web-preview` の Web プレビューは引き続き保持されています。データセット画像の閲覧およびアップロードフローは、本番クライアントの Asset Store セッション、集中ネットワーク層、および HTTPS 境界の下で再実装されています。

現在の HAP は未署名であり、実機 Phone／エミュレータによる完全な受け入れ検証の証拠はありません。ビルドの成功は、Camera Surface の動作、実行時権限、署名済みインストール、実モバイルネットワーク、または実際のクラウドトレーニングが検証済みであることを証明するものではありません。
