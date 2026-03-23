# Jacke-ru Agent Guide

## Product Spine
- The app is for caring for owned local music, not streaming.
- The core loop is import -> inspect gaps -> edit tags/artwork -> complete albums -> admire the shelf.
- MVP scope stays centered on tag editing and collection browsing.

## Architecture Rules
- Keep `View`, `Model`, and `Service` responsibilities separate.
- Prefer lightweight local persistence over premature infrastructure.
- Imported files are copied into the app sandbox before mutation.
- Every metadata write creates a recoverable backup.
- Artwork is normalized to square JPEG before embedding.

## Repo Workflow
- Use `project.yml` as the single source of truth for the Xcode project.
- Regenerate `Jackeru.xcodeproj` with `xcodegen generate` after project changes.
- Keep product decisions in `docs/` so the implementation and roadmap do not drift.

## Documentation Rules
- Keep `AGENTS.md` concise; use it as an index and operating guide, not a long-form research dump.
- Put competitor research and product positioning updates in `docs/competitive-analysis-ja.md`.
- Put playback-first UX decisions and wireframes in `docs/playback-wireframes-ja.md`.
- Put prioritized UI cleanup and wiring tasks in `docs/ui-improvement-tasks-ja.md`.
- Put iPhone device verification steps in `docs/iphone-device-test-checklist-ja.md`.
- Put remaining backlog grooming and implementation sequencing in `docs/unimplemented-tasks-ja.md`.
- Update `docs/status.md` and `docs/retrospective.md` when scope or implementation tradeoffs change.

## Docs Map
- `README.md`: quickstart and app overview.
- `docs/product-plan.md`: concept, IA, data model, screen flow, implementation order.
- `docs/status.md`: implemented and deferred scope.
- `docs/research.md`: external references and compatibility notes.
- `docs/competitive-analysis-ja.md`: 競合比較、差別化ポイント、日本語のポジショニング整理。
- `docs/playback-wireframes-ja.md`: 再生機能を補助機能として足すときの画面設計と UX ルール。
- `docs/ui-improvement-tasks-ja.md`: 画面ごとの改善タスク、優先順位、実装メモ。
- `docs/iphone-device-test-checklist-ja.md`: iPhone 実機での確認手順、合格条件、記録欄。
- `docs/unimplemented-tasks-ja.md`: 残タスクの優先度付き一覧、実装済み範囲、次の着手候補。
- `docs/retrospective.md`: tradeoffs and next iterations.
