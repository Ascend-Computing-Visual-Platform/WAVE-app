# HarmonyOS モバイル API 監査

[English](../../../mobile-api-audit.md) · [简体中文](../../zh-CN/docs/mobile-api-audit.md) · [繁體中文](../../zh-TW/docs/mobile-api-audit.md) · **日本語** · [Français](../../fr/docs/mobile-api-audit.md) · [Español](../../es/docs/mobile-api-audit.md)

> 監査日：2026-08-01
> App ブランチ：`codex/migrate-harmony-console`、バックエンドコントラクト参照元：WAVE-cloud `codex/feat-harmony-mobile-mvp`
> 根拠：FastAPI ルート／OpenAPI、Pydantic／SQLAlchemy モデル、バックエンドサービスおよびテスト、Web API クライアント。HarmonyOS クライアントは `/api/v1/*` のみを厳格に使用する。

## 概要

WAVE-cloud はすでに Phone MVP の読み取り系コントロールプレーンをサポートしています：ログイン／ユーザー、ワークスペース、ルートレベルプロジェクト、バージョン、データセット、モデル、アクティビティ、Job サマリー／詳細／結果／チェックポイント、TaskSpec 検証、Pipeline プレビュー／キュー登録、コンピュートカタログ／見積もり、Mock 台帳、および owner-scoped ONNX Runtime 単一画像推論です。

本ブランチでは、モバイル側のセキュリティループを閉じるために 4 種類のバックエンドコントラクトを追加しました：

1. 固定スキーマの Job `pause`/`resume`/`retry`/`cancel` および owner-only の有界ログ末尾取得（tail）；
2. `/pipelines/jobs` に対するユーザー単位（user-scoped）の `Idempotency-Key` リプレイ／競合／同時実行保護；
3. デフォルト無効・整数セント単位・べき等・一意の `BillingLedger` を備えた Mock チャージおよびオーナー向け台帳照会；
4. 推論アップロード時の MIME／空ファイル／サイズ検証、ならびに request id、モデルバージョン、タスク種別、および実際の総レイテンシ返却。

残存する主なギャップ：

- 認証は access token のみを発行し、refresh token、リフレッシュ API、およびサーバー側失効機能は未提供；
- Pipeline 作成は `queued` 状態の TrainingJob を永続化するのみであり、実際のトレーニングには後段の Training Agent／ComputeSession／Provider 実行層が必要；
- 再利用可能な test-job 作成／実行コントラクトが存在しないため、モバイルクライアントはテストジョブを捏造しない；
- プロジェクト一覧はデフォルトでルートレベルプロジェクトのみを返し、閲覧可能な全プロジェクトを一度に返す軽量な集約 API は未提供；
- SKU 価格／在庫、Provider readiness、ペイロードプレビュー、プリフライトチェック、またはシミュレーションは、実際のクラウドリソースが作成された証拠ではない；
- サーバーは Socket.IO に対応しているが、ローカルの API 24 ツールチェーンで検証済みの ArkTS Socket.IO クライアントが存在しないため、MVP ではフォアグラウンド 5 秒間隔の REST ポーリングを使用；
- アカウント削除は現在 owner-only の申請・照会・取り下げコントラクトを提供しており、申請は手動審査に入るため、オブジェクトストレージ／バックアップ削除済みと偽ることはしない。

## 実行および真実性の境界

| 機能 | 現在のコード状況 | Phone UI での位置づけ |
|---|---|---|
| ローカル Training Agent | 認証・取得を行い一部トレーニングジョブを実行可能 | `queued` 後は実行層を待機。DB の状態はトレーニング完了の証拠ではない |
| AutoDL | 過去の実環境受け入れパイプラインあり | live 設定が整っている場合に投入可能。UI は今回の実実行が行われたとは主張しない |
| Huawei ModelArts | 実際の作成／状態確認／停止／アーティファクト取得パイプラインあり | ウィザードはコントラクト選択とキュー登録のみを行い、スマートフォンからサーバーを迂回して Provider へ直接接続しない |
| Aliyun PAI | アダプターのみ。実アカウントでの受け入れ検証は未実施 | 実際のクローズドループを主張してはならない |
| Mock プラットフォーム口座 | シミュレーション用コントロールプレーン | 常に「プラットフォームテスト残高のみであり、実際の決済や出金可能な資産を表すものではありません。」と表示 |
| `/deploy/inference` | 実際の owner-scoped ONNX Runtime CPU 単一画像推論 | 検出（detection）出力は完全描画。分類／セグメンテーション／追跡は構造化フィールドのみ予約 |
| FunctionGraph／一部クラウドデプロイ | プレビュー／コントラクトのみ | 公開済みの実サービスとして表示しない |

コード上の根拠は主に `backend/app/tasks/training_agent_worker.py`、`backend/app/routers/jobs.py`、`backend/app/routers/compute.py`、`backend/app/services/compute_providers/`、`backend/app/routers/deploy.py` および関連テストにあります。

## Phone MVP が実際に使用する API

ログイン以外の全エンドポイントには Bearer JWT が必要です。すべての認可はサーバー側の owner／workspace／project／dataset チェックによって強制され、クライアント側のフィルタリングは認可境界ではありません。

| シナリオ | メソッドとパス | レスポンス／制約 |
|---|---|---|
| ログイン | `POST /auth/login` | `form-urlencoded`。access token + user を返却。refresh token なし |
| ユーザー復元 | `GET /auth/me` | 既存トークンを使用。401 でログイン画面へ戻る |
| 削除申請の提出 | `POST /auth/me/deletion-requests` | 現在のユーザー対象、固定の二次確認あり。申請 ID と `pending`/`processing` 状態を返却し、即時削除は行わない |
| 削除申請の照会 | `GET /auth/me/deletion-requests/latest` | 現在のユーザーの最新申請のみを返却。クライアント側で状態を表示 |
| ワークスペース | `GET /workspaces/` | 現在のユーザーのワークスペース、ロール、およびリソース件数 |
| ルートレベルプロジェクト | `GET /workspaces/{slug}/projects` | プロジェクトごとの read 権限を検証。フォルダ内ネストプロジェクトは除外 |
| プロジェクトバージョン | `GET /workspaces/{slug}/projects/{projectSlug}/versions` | プロジェクト詳細およびトレーニング TaskSpec の `version_id` に使用 |
| データセット | `GET /datasets` | データセットサービスの権限でフィルタリング。プロジェクト概要および画像収集先の選択に使用 |
| データセット画像閲覧 | `GET /datasets/{id}/browse?page_size=24` | 現行の `preview_url` とページネーションを返却。サーバー側で read 権限を強制 |
| 単一画像アップロード | `POST /datasets/{id}/images` | multipart JPEG。サーバー側で write 権限を強制し、pending 状態のアノテーションタスクを作成 |
| プロジェクトモデル | `GET /models?project_id={id}` | トレーニング詳細でモデルを表示。カメラ推論では `.onnx` のみ選択 |
| 最近のアクティビティ | `GET /activity/?limit=10` | Job／Copilot アクティビティのサマリー |
| Job 一覧／プロジェクト別 | `GET /jobs`、`GET /jobs?project_id={id}` | owner-only。クライアント側でプロジェクト／ステータス別に表示フィルタリング |
| Training Agent 準備状況 | `GET /jobs/agent/status` | configured／online／runner／last seen のみ返却。Agent シークレットは返却しない |
| Job 詳細 | `GET /jobs/{id}` | created／updated／start／finish、進捗、metrics／history、利用可能な provider／device／cost／failure フィールドを含む |
| 最近の Job ログ | `GET /jobs/{id}/logs?limit=30` | owner-only の有界末尾ログ。Agent 側で直近 100 件を永続化 |
| Job 結果 | `GET /jobs/{id}/result` | 最終メトリクス、アーティファクト、出力モデル、デプロイ準備状況 |
| チェックポイント | `GET /jobs/{id}/checkpoints` | OBS またはローカルのチェックポイントメタデータ |
| 固定 Job 制御 | `POST /jobs/{id}/control` | `action` は `pause`/`resume`/`retry`/`cancel` に限定。不正な状態遷移は 409。`control_plane_only=true` |
| クラウド Job 停止 | `POST /jobs/{id}/stop` | cloud かつ remote job id がある場合のみ対象。実際の結果は Provider コールバックに従う |
| タスクテンプレート | `GET /task-templates` | ウィザードにおける task／model／dataset 形式の組み合わせの唯一の正規ソース |
| TaskSpec 検証 | `POST /task-specs/validate` | 厳格な Pydantic 検証と警告を返却。トレーニングは実行しない |
| Pipeline プレビュー | `POST /pipelines/preview` | コントロールプレーンの計画／ステップのみ返却。リソースは作成しない |
| べき等 queued Job 作成 | `POST /pipelines/jobs` + `Idempotency-Key` | queued TrainingJob を作成。同一キー・同一パラメータはリプレイ、同一キー・異なるパラメータは 409 |
| SKU 一覧 | `GET /compute/skus` | `mock_price`、notes、`available_count` を含む。UI に出典／種別を表示必須 |
| クラウド Provider 準備状況 | `GET /compute/providers/status` | 各 Provider の simulation／live モードおよび設定済み／不足設定名のみ返却。シークレット値は返却しない |
| Mock 口座 | `GET /compute/account` | `balance`/`frozen`/`available`（セント単位）、`mock=true` |
| トレーニング見積もり | `POST /compute/quote` | 読み取り専用の参考見積もりと口座残高確認。ComputeSession は作成しない |
| Mock チャージ | `POST /compute/account/mock-grant` | 整数セント、上限あり、owner + べき等キー、台帳 ID 付与、デフォルト無効 |
| Mock 台帳 | `GET /compute/account/ledger?limit=30` | owner-only。台帳 ID、変更前後残高、タイムスタンプ、Mock フラグを返却 |
| 実単一画像推論 | `POST /deploy/inference?model_id=...` | multipart JPEG、owner チェック、実際の ONNX Runtime、最大 20 MB |

## バックエンド互換性調整

| 変更内容 | セキュリティ／互換性戦略 | テスト観点 |
|---|---|---|
| Job の `created_at`、`metric_history`、`recent_logs` | レスポンス／有界 JSON フィールドの追加のみ。既存フィールドは削除しない | 旧一覧／詳細との互換性、直近 100 件のメトリクス／ログ上限 |
| `POST /jobs/{id}/control` | JWT owner チェック、サーバー側固定 action／遷移テーブル、不正状態で 409 | 認証／owner、`pause`/`resume`/`retry`/`cancel`、不正遷移 |
| `GET /jobs/{id}/logs` | JWT owner チェック、有界 limit、末尾のみ返却 | 他ユーザー拒否、limit／tail |
| Pipeline のべき等性 | 安全なキー検証、user + key から決定論的な Job ID へマッピング、TaskSpec へフィンガープリントを紐付け、同時実行時の一意制約競合を捕捉 | 同一 Job リプレイ、パラメータ競合時 409、不正キー 422 |
| Mock チャージ／台帳 | デフォルト `false` フラグ、現在の JWT ユーザー、有界な整数セント、決定論的 ledger ID、DB 一意性／同時実行処理 | 成功／リプレイ／異金額競合／認証／トグル |
| `/deploy/inference` | 従来の `predictions`/`image`/`runtime`/`latency`/`output_shape`/`model_id` を維持しつつフィールド追加のみ。前処理／後処理レイテンシは捏造しない | owner、互換フィールド、MIME、空ファイル、サイズ上限 |
| アカウント削除申請 | owner-only、固定確認文字列、pending 申請のべき等再利用。即時削除はデフォルト無効 | 認証、確認文字列、作成／照会／再利用／取り下げ、危険な DELETE ゲート |

現行ブランチのリグレッション結果は `docs/mobile-testing.md` を参照してください。過去のベースライン数値を現行リリースブランチの検証結果として代用してはなりません。

## Socket.IO 監査結果

- ASGI エントリポイント：`app.main:asgi_app`、パス：`/socket.io`。
- 接続認証：`{ token: accessToken }`。成功時に `user:{userId}` ルームへ参加。
- `job_subscribe`/`job_unsubscribe` のペイロードは `{ job_id }` で、サーバー側で owner 検証を実施。
- サーバー側のタスクイベントには `job:metrics`、`job:log`、`activity:updated` が含まれる。

素の WebSocket クライアントは Socket.IO を直接代替できません。現行 MVP は REST ポーリングを維持し、バックグラウンドでは停止し、フォアグラウンド復帰時に即座に再同期します。
