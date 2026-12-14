# HarmonyOS Phone MVP 開発ガイド

[English](../../../mobile-development.md) · [简体中文](../../zh-CN/docs/mobile-development.md) · [繁體中文](../../zh-TW/docs/mobile-development.md) · **日本語** · [Français](../../fr/docs/mobile-development.md) · [Español](../../es/docs/mobile-development.md)

## 環境ベースライン

| ツール | 監査済みバージョン／パス |
|---|---|
| DevEco Studio | `243.24978.46.36.611300`、`E:\DevEco Studio` |
| HarmonyOS SDK | `6.1.1.125`、API 24 |
| OHPM | `6.1.2.285` |
| Hvigor / plugin | `6.24.4` |
| Node / JBR | DevEco Studio 同梱、JBR 21 |

本プロジェクトは ArkTS、ArkUI、Stage/UIAbility、Navigation、Camera Kit、Asset Store Kit、Network Kit、Image Kit、OHPM、および Hvigor Wrapper を使用します。ターゲット SDK は `6.1.1(24)`、互換 SDK は `6.0.0(20)`、対象デバイス種別は `phone` のみ、バンドル名は `com.wavecloud.mobile` です。プロジェクト構成と設定はローカルの DevEco Empty Ability テンプレートおよび API 24 の `d.ts` 定義に準拠しています。

## プロジェクトを開く・ビルドする

DevEco Studio で **Open** を選択し、次のパスを開きます：

```text
D:\GitHub\WAVE\repos\WAVE-app
```

> `D:\GitHub\WAVE-app` 経由では開かないでください。そのパスは NTFS ジャンクションであり、Hvigor 6.x は
> `fs.realpathSync.native(moduleDir) === moduleDir` を検証するため、ジャンクションが実パスへ解決されると
> `00303149 Configuration Error / Path not found` が発生し、モジュール認識に失敗して Run 構成が空になります。

初回オープン時は OHPM／Hvigor の同期完了を待ってください。同一のフローは CLI からも再現できます：

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

`hvigorw.bat` はまず `DEVECO_STUDIO_HOME` を参照し、未設定の場合はローカルの `E:\DevEco Studio` にフォールバックします。IDE 同梱の Node、JBR、SDK、Hvigor を使用し、SDK の自動ダウンロードは行いません。

ビルド成果物：

```text
mobile\harmony\entry\build\default\outputs\default\entry-default-unsigned.hap
```

## 署名とデバイス

本リポジトリでは意図的に `signingConfig` を省略しています。ローカルデバッグ時は `local-signing.json5`（Git 管理外）の内容を `build-profile.json5` にマージし、`products[].signingConfig` を `default` に向けてください。署名マテリアルは `D:\Doc\真·学习资料\揭榜挂帅`（`wavecloud_release.p12`、`WAVE Release Profile 2026Release.p7b`、`WAVE Release 2026.cer`）にあります。この release 署名セットは Pura 90 エミュレータ（HarmonyOS 6.1.1 API 24）へのインストールを確認済みです。コミット前に `git checkout -- build-profile.json5` で元に戻してください。証明書の秘密鍵、パスワード、プロファイル、および個人用署名ファイルは決して Git にコミットしないでください。

あるいは、DevEco の **Project Structure / Signing Configs** を使用してデバッグ用署名構成を自動生成することもできます。デバイス側では `.\scripts\run-on-emulator.ps1` を実行すると、ビルド・インストール・起動を一括で行えます。

初回実機受け入れ時は `docs/mobile-testing.md` の手動チェックリストに従い、特に `CAMERA` 拒否／再試行、Surface 再生成、フォアグラウンド／バックグラウンド時の解放、オフラインサマリー、およびリクエストキャンセルを重点的に確認してください。

## デモビルド

`-p buildMode=demo` により、バックエンドに接続せず機能紹介動画を録画するためのデモパッケージ（`DEMO_MODE=true`）を生成できます。ビルド、インストール、および録画手順は [デモビルドおよび録画スクリプト](demo-recording.md) を参照してください。ルートの `build-profile.json5` にある `buildModeSet` には `demo` エントリを維持してください。ローカル署名変更を元に戻す際に誤って削除しないよう注意してください。

## バックエンド結合

クライアントは WAVE-cloud の `/api/v1` のみを呼び出します。debug のデフォルト値は `entry/build-profile.json5` に定義されており、debug ログイン画面からサーバーアドレスを切り替えられます。スマートフォン上では `127.0.0.1` が端末自身を指すため、結合テスト時は端末から到達可能な LAN IP または HTTPS ドメインを指定し、末尾の `/api/v1` を維持してください。release ログイン画面ではアドレス切替が非表示になり、デフォルトで `https://wave-acvp-cloud.site/api/v1` を使用します。`entry/hvigorfile.ts` は Hvigor パラメータ `waveReleaseApiBaseUrl`、環境変数 `WAVE_RELEASE_API_BASE_URL`、release 設定デフォルト値の優先順位で上書き値を解決します。上書き値は HTTPS である必要があり、不正な URL はコンパイル前にエラーとなります。

- debug ビルドではローカル検証用に LAN HTTP を許可します。
- release ビルドのデフォルトは `https://wave-acvp-cloud.site/api/v1` です。スクリプトはサンプルドメイン、プライベート／内部アドレス、非 HTTPS URL、および `/api/v1` で終わらないパスを拒否します。実行時にも `ApiClient.requireAllowedTransport()` が非 HTTPS およびカスタムアドレス上書きを拒否します。
- スマートフォンとバックエンド間で相互通信が可能であり、ファイアウォール／ゲートウェイが API ポートを許可し、HTTPS 証明書チェーンが信頼されていることを確認してください。

推論を実行する前に、現在のアカウントが WAVE 上で実行可能な `.onnx` ファイルをアップロードし、対象プロジェクトに関連付けている必要があります。クライアントはそのプロジェクト内で現在のユーザーが読み取り可能な ONNX モデルのみを一覧表示し、ハードコードされたサンプルモデルは同梱せず、失敗時に偽の予測結果を生成することもありません。

## Mock 台帳設定

模擬チャージはデフォルトで無効です。ローカル開発／デモ環境でのみ明示的に有効化してください：

```text
COMPUTE_MOCK_GRANT_ENABLED=true
```

本番環境では `false` のままにしてください。新しい `/compute/account/mock-grant` は整数セント、owner-scoped べき等キー、および `BillingLedger` を使用します。旧 `/compute/account/dev-grant` も同じトグルで保護されています。いずれも実際の決済経路や Provider ウォレットには接続しません。

## セキュリティおよびコーディング規約

- API ペイロードには必ず明示的な ArkTS インターフェースを定義し、ソースコードに `any`/`unknown` を導入しないこと。
- ページ側で HTTP リクエスト、Bearer ヘッダー、具体的なサービス URL を直接組み立てないこと。エンベロープ／ステータス／エラー／タイムアウト／キャンセル処理は `ApiClient` に集約する。
- パスワードは現在のログインリクエストのみに使用し、成功後に消去する。access token は Asset Store／メモリのみに保存する。
- Preferences にはサニタイズ済みサマリーのみを保存し、トークン、パスワード、生フレーム、全量ログ、またはハイパーパラメータは保存しない。
- カメラ処理経路では、エラー、システム割り込み、ページ非表示、または破棄時にタイマー／リクエストを停止し、`PixelMap`/`ImageSource`/`Packer`/session/output/input を解放すること。
- Job の文言では、コントロールプレーン状態、Training Agent による実実行、およびリモート Provider 操作を明確に区別すること。Mock 価格、見積もり、プレビュー、準備状況チェックを作成済みリソースとして表現しない。
- 変更ごとに少なくとも関連する `pytest`、Hypium テスト、および `assembleHap` を実行し、リリース前にはバックエンドの全量リグレッションスイートを実行すること。
