# OneDrive 백업 스크립트

## 파일
- `scripts/onedrive-backup.ps1`
- `scripts/install-onedrive-backup-task.ps1`

## 기본 동작
- 원본: `D:\Claw\workspace`
- 대상: OneDrive 아래 `Claw-backups\current` (단일 폴더, 증분 백업)
- 로그: `Claw-backups\logs`
- 기본 실행: 매일 18:00 (Claw Sync 작업)
- 기본 복사 방식: robocopy `/E` 증분 복사 — 변경/신규 파일만 복사, 동일 파일은 건너뜀, 삭제 동작 없음
- 미러(`/MIR`)는 사용하지 않음 (원본에서 지운 파일도 백업에는 남음)
- 압축 보관: 백업 후 `current` 전체를 `Claw-backups\archives\backup-YYYY-MM-DD.zip`으로 압축 저장 (일별 스냅샷)
- 보관 주기: 기본 30일 (`-RetentionDays`, 0이면 정리 안 함). 30일 지난 ZIP·로그·구 방식 날짜 폴더 자동 삭제

## 수동 실행
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\onedrive-backup.ps1
```

## 설치
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\install-onedrive-backup-task.ps1
```

## 옵션
예: 대상 폴더를 직접 지정
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\onedrive-backup.ps1 -DestinationRoot "$env:OneDrive\Backups"
```

미러 방식은 더 이상 사용하지 않음. 백업은 단순 복사로 유지.

## 제외 폴더
기본 제외:
- `.git`
- `node_modules`
- `dist`
- `build`
- `coverage`
- `.next`
- `.cache`
- `tmp`
- `temp`
- `out`
- `bin`
- `obj`

원하면 제외 목록을 줄이거나 늘릴 수 있음.
