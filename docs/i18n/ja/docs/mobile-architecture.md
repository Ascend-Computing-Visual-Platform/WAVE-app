# HarmonyOS モバイル MVP アーキテクチャ

[English](../../../mobile-architecture.md) · [简体中文](../../zh-CN/docs/mobile-architecture.md) · [繁體中文](../../zh-TW/docs/mobile-architecture.md) · **日本語** · [Français](../../fr/docs/mobile-architecture.md) · [Español](../../es/docs/mobile-architecture.md)

> 対象プラットフォーム：HarmonyOS Phone
> ツールチェーン：DevEco Studio 6.1、HarmonyOS 6.1.1 / API 24、OHPM 6.1.2.285、Hvigor 6.24.4
> プロジェクト：独立リポジトリ `Ascend-Computing-Visual-Platform/WAVE-app`

## 製品スコープ

初回リリースは WAVE-cloud 向けのモバイルコンソール兼カメラクラウド推論クライアントであり、以下を含みます：

- 実際の WAVE アカウントでのログイン、Asset Store からの access token 復元、および 401 時のログイン画面復帰；
- 4 つの下部タブ：ホーム、プロジェクト、タスク、マイページ；
- ワークスペース、ルートレベルプロジェクト、データセット、プロジェクトバージョン、モデル、アクティビティ、Job、および Mock 口座のサマリー表示；
- システム画像ピッカー、有界 JPEG リサイズ、ユーザーが書き込み可能なデータセットへのアップロード、および最新画像の閲覧；
- Job のフィルタリングおよび詳細表示：進捗、現在／履歴メトリクス、loss 折れ線グラフ、最新ログ、タイムスタンプ、Provider／デバイス／費用の境界、失敗情報、結果、アーティファクト、チェックポイント；
- 小画面向け 6 ステップトレーニングウィザード：サーバー側の実テンプレート制約、validate、quote、preview、およびべき等な `queued` Job 作成；
- デフォルト無効・整数セント単位・べき等で監査可能な Mock チャージ；
- Camera Kit リアプレビュー、圧縮 JPEG フレーム取得、単一インフライトのバックプレッシャー、輻輳スロットリング、owner-scoped ONNX Runtime 推論、および検出枠オーバーレイ；
- 有界オフラインサマリー、オフライン時の書き込み操作無効化、再接続時の再同期、ダークモードリソース、およびセーフエリア対応。

MVP スコープ外：再帰的なプロジェクトフォルダ、データ／モデルの一括アップロード、Workflow Canvas、アノテーション、実際の決済、動画ストリーミング、オンデバイスオフライン推論、および分類／セグメンテーション／追跡の完全な可視化。単一画像のデータセット収集は MVP に含まれます。バックエンドに監査可能な test-job 作成コントラクトが存在しないため、「テストを開始」は明示的に無効化されています。

## 情報アーキテクチャ

```text
Navigation
├── ログイン：開発用サーバーアドレス、ユーザー名／パスワード、セッション復元
└── 認証済み Tabs
    ├── ホーム：ワークスペース、ステータス概要、クイックトレーニング／カメラ／画像収集、要注意 Job、アクティビティ
    ├── プロジェクト：一覧 → プロジェクト詳細 → バージョン／データセット／モデル／Job／画像収集
    │                        ├── 6 ステップトレーニングウィザード
    │                        └── カメラクラウド推論
    ├── タスク：プロジェクト／ステータス絞り込み → Job 詳細／制御／結果／ログ
    └── マイページ：アカウント、ワークスペース、Mock 台帳／SKU／quote／ledger、ネットワーク／プライバシー／ビルド情報、サインアウト
```

`Navigation`/`NavPathStack` が詳細画面およびワークフロー遷移を管理し、`Tabs` が 4 つの主要エントリポイントを固定配置します。

## レイヤー構成

```mermaid
flowchart TD
  UI["ArkUI Index / InferencePanel / DatasetCollectorPanel"]
  Domain["Auth / Console / JobCreation / Inference / DatasetCollection サービス層"]
  HTTP["型付き ApiClient：Bearer・エンベロープ・タイムアウト・キャンセル・HTTPS ポリシー"]
  Cache["SummaryCache：サニタイズ済み Preferences サマリー"]
  Vault["TokenVault：Asset Store"]
  Camera["CameraFrameController + FrameCompressor"]
  Mapper["OverlayMapper 純粋座標変換"]
  API["WAVE-cloud /api/v1"]

  UI --> Domain --> HTTP --> API
  UI --> Cache
  UI --> Vault
  UI --> Camera --> Domain
  Domain --> Mapper --> UI
```

- `config/`：開発用 API デフォルト値の一元管理。ページ内に具体的なサービス URL をハードコードしない。
- `entryability/`：Stage モデルの `UIAbility`。
- `pages/`：ルート Navigation、ログイン、4 タブ、およびプロジェクト／Job／トレーニングウィザードの遷移先。
- `components/`：カメラクラウド推論およびデータセット画像収集の垂直スライス。
- `models/`：明示的な ArkTS インターフェース定義。ソースコード内に `any`/`unknown` はゼロ。
- `services/`：業務 API オーケストレーション。ページは `HttpRequest` を直接インスタンス化しない。
- `security/`：Asset Store における access token のライフサイクル管理。
- `state/`：インメモリセッションおよびサニタイズ済みサマリーキャッシュ。
- `camera/`：実行時権限、リア Preview/PhotoOutput、有界 JPEG 再圧縮、およびリソース解放。
- `inference/`：検出バウンディングボックスの crop／scale／rotation／mirror／contain／cover マッピングを行う純粋関数。

本プロジェクトには Android、Kotlin、Java、または Compose の実装は一切含まれていません。

## ネットワーク、セッション、およびオフラインモード

- ログインは `form-urlencoded` を使用し、業務リクエストには Bearer トークンを一元注入します。推論およびデータセットアップロードには Network Kit の multipart JPEG を使用します。
- `ApiClient` が HTTP ステータスコード、`ok/error/detail` エンベロープ、401/403、402、404、409、422、接続／読み取りタイムアウト、およびキャンセルを統一的に処理します。
- すべての Network Kit リクエストに接続／読み取りタイムアウトを設定し、ページの非表示または破棄時に `cancelAll` を呼び出します。非 DEBUG ビルドでは HTTPS のみを許可します。
- サーバーは refresh token を発行しません。実際の 401 を受信すると Asset Store とインメモリセッション状態を消去してログイン画面へ戻ります。クライアント側でリフレッシュを偽装することはありません。
- パスワードはログイン後に消去され、access token は Asset Store／メモリのみに保持されます。エラーメッセージにトークン、パスワード、Provider 認証情報、または生フレームが露出することはありません。
- 同期成功後、`SummaryCache` はサニタイズ済みのユーザー／ワークスペース／プロジェクト／Job サマリーを保存します。バックエンドへ到達できない場合はキャッシュ時刻を表示し、書き込み操作を無効化し、手動リトライで接続を回復します。
- Job はフォアグラウンドで即時同期し、単一実行（single-flight）の 5 秒ポーリングを行います。バックグラウンドではポーリングを停止します。素の WebSocket を Socket.IO と偽って使用することはありません。

## トレーニングおよび課金境界

6 ステップウィザードは、サーバーが返すタスクテンプレート／モデル／データセット形式の組み合わせのみを使用して、実在するプロジェクト、データセット、プロジェクトバージョン、および対応モデルを選択します。任意のチェックポイントもバックエンドの許可リストに含まれるファイル名のみを表示します。その後、ユーザーは `epochs`/`batch`/`imgsz`/`optimizer`/`lr`/`workers` を設定し、ローカル GPU Agent、ローカル Docker、または ModelArts コントラクトを選択します。

`/task-specs/validate`、`/compute/quote`、および `/pipelines/preview` はすべて実際の読み取り専用コントロールプレーン呼び出しです。確認後、ユーザー単位で安定した `Idempotency-Key` を付与して `/pipelines/jobs` を呼び出します。リプレイ時は同一の Job を返し、パラメータが競合する場合は 409 を返します。返却ステータスは `queued` であり、スマートフォン側で自動的に `ComputeSession` を作成したり、トレーニングが開始されたと主張したりすることはありません。

Mock チャージは上限付きの整数セントのみを受け付け、現在のユーザーを検証し、べき等リプレイ／競合検知をサポートし、決定論的な台帳 ID を生成し、デフォルト無効のサーバー側トグルによって保護されています。UI には常に「プラットフォームテスト残高のみであり、実際の決済や出金可能な資産を表すものではありません。」と表示されます。

## カメラクラウド推論

```text
ユーザーがプロジェクト／プロジェクト内 ONNX モデルを選択
  → 利用目的の案内および実行時 CAMERA 権限の付与
  → リア Preview + PhotoOutput JPEG
  → Image Kit リサイズ（長辺 ≤ 640）／品質 72 での再エンコード
  → 5/2/1/0.5 FPS スケジューラ、単一インフライトアップロード、RTT 輻輳スロットリング
  → JWT POST /api/v1/deploy/inference
  → owner-scoped ONNX Runtime CPU
  → request/model/task/image/prediction/latency の構造化レスポンス
  → 検出バウンディングボックス座標マッピングおよび ArkUI オーバーレイ描画
```

クライアントはクライアント RTT、サーバー総レイテンシ、ONNX レイテンシ、実効 FPS、アップロード／スキップフレーム数、JPEG バイト数、および解像度を表示します。前回のリクエストが完了していない間、新しいフレームはスキップされます。停止、ページ非表示、Surface 破棄、またはシステムカメラ割り込みが発生すると、スケジューリングを停止し、ネットワークリクエストをキャンセルし、session／output／input リソースを解放します。生フレームがディスクに保存されることはありません。

`OverlayMapper` は UI／Camera に依存しない純粋関数であり、センタークロップ、cover／contain、0/90/180/270 度回転、水平ミラー、およびクランプを処理します。現在リアカメラでは rotation 0／mirror false を使用していますが、実機センサーの向きおよび Surface の挙動については実機検証が引き続き必要です。

## 権限とプライバシー

宣言されている権限は `ohos.permission.INTERNET`、`ohos.permission.GET_NETWORK_INFO`、および `ohos.permission.CAMERA` のみです。カメラ画面では最初にアップロード用途を説明し、ユーザーがシステム認可をトリガーするまで待機します。拒否された場合でも他画面をブロックせず、再試行およびシステム設定への案内を提供します。

モバイルクライアントはデータベース、OBS AK/SK、Provider トークン、オンライン推論 API キー、または署名用秘密鍵に直接アクセスしません。高リスクなリモート停止操作は、サーバー側認可、固定スキーマ、およびクライアント側の二次確認によって制約されています。
