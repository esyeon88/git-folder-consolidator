# 사용 예시

이 문서는 Git Folder Consolidator의 다양한 사용 시나리오와 실제 예시를 보여줍니다.

## 📋 시나리오별 사용법

### 1. 기본적인 프로젝트 통합

**상황**: 개발 중인 프로젝트가 Desktop과 Documents 폴더에 각각 있음

```bash
# 1단계: 어떤 변경이 일어날지 확인
./git_folder_consolidator.sh --dry-run ~/Desktop/myproject ~/Documents/myproject

# 출력 예시:
# [SUCCESS] Most recent folder identified: ~/Desktop/myproject
# [INFO] Would consolidate to: ~/Desktop/myproject
# [INFO] Would remove: ~/Documents/myproject

# 2단계: 실제 통합 실행
./git_folder_consolidator.sh --backup ~/Desktop/myproject ~/Documents/myproject
```

### 2. 회사에서 개인 GitHub으로 프로젝트 이전

**상황**: 회사 프로젝트를 개인 GitHub으로 이전하면서 여러 복사본 정리

```bash
# 개인 GitHub에 새 저장소 생성 후
./git_folder_consolidator.sh \
  --backup \
  --remote https://github.com/username/myproject.git \
  ~/dev/company-project \
  ~/Desktop/company-project \
  ~/backup/company-project

# 통합 완료 후 수동으로 push
cd ~/dev/company-project
git push -u origin main
```

### 3. 여러 버전의 프로젝트 중 최신 선택

**상황**: 3개의 다른 위치에 같은 프로젝트가 있음

```bash
# 모든 폴더 분석하여 가장 최신 버전 선택
./git_folder_consolidator.sh --dry-run \
  ~/dev/project-v1 \
  ~/Desktop/project-latest \
  ~/Downloads/project-backup

# 결과 확인 후 실행
./git_folder_consolidator.sh --backup \
  ~/dev/project-v1 \
  ~/Desktop/project-latest \
  ~/Downloads/project-backup
```

### 4. 특정 위치로 통합 후 이동

**상황**: 프로젝트를 정리하여 workspace 디렉토리로 이동

```bash
./git_folder_consolidator.sh \
  --backup \
  --output ~/workspace \
  ~/dev/scattered-project \
  ~/Desktop/scattered-project

# 결과: ~/workspace/scattered-project 에 통합된 프로젝트 생성
```

## 🎯 실제 사용 사례

### 사례 1: 개발자의 프로젝트 정리

**Before:**
```
~/dev/myapp/                 (커밋: 150개, 날짜: 2024-08-15)
~/Desktop/myapp/             (커밋: 167개, 날짜: 2024-10-07) ← 최신
~/Downloads/myapp-backup/    (커밋: 145개, 날짜: 2024-08-10)
```

**Command:**
```bash
./git_folder_consolidator.sh --backup ~/dev/myapp ~/Desktop/myapp ~/Downloads/myapp-backup
```

**After:**
```
~/Desktop/myapp/             (통합된 최신 버전)
git_consolidation_backup_20241007_143022/  (백업 폴더)
├── myapp/                   (~/dev/myapp 백업)
├── myapp/                   (~/Desktop/myapp 백업)
└── myapp/                   (~/Downloads/myapp-backup 백업)
```

### 사례 2: 팀 프로젝트에서 개인 저장소로 이전

**Before:**
```
~/work/team-project/         (회사 remote)
~/Desktop/team-project/      (로컬 작업 버전)
```

**Command:**
```bash
# GitHub에서 개인 저장소 생성 후
./git_folder_consolidator.sh \
  --backup \
  --remote https://github.com/myusername/personal-project.git \
  ~/work/team-project \
  ~/Desktop/team-project

# 통합 후 개인 저장소에 push
cd ~/work/team-project  # 또는 결과 경로
git push -u origin main
```

## ⚠️ 주의사항과 해결책

### 문제 1: Uncommitted 변경사항

**상황**: 한 폴더에 커밋되지 않은 변경사항이 있음

```bash
# Dry-run 결과:
# [INFO] Analyzing: ~/dev/project
#   └ Uncommitted changes: 5
#   └ Stashes: 1

# 해결책: 먼저 변경사항 처리
cd ~/dev/project
git add .
git commit -m "Save work in progress"
# 또는
git stash push -m "Work in progress"

# 그 후 통합 실행
```

### 문제 2: Unique 커밋 발견

**상황**: 각 폴더에 다른 고유 커밋이 있음

```bash
# 스크립트 실행 시 경고:
# [WARNING] Found 3 unique commits in ~/Desktop/project:feature-branch
# [WARNING]   └ Consider merging: git merge temp_project/feature-branch

# 해결책: 수동으로 merge 처리
cd ~/결과폴더
git merge temp_project/feature-branch
# 충돌 해결 후
git commit
```

### 문제 3: 권한 오류

```bash
# 오류: Permission denied
chmod +x git_folder_consolidator.sh

# 폴더 권한 문제
sudo chown -R $USER:$USER ~/problematic/folder
```

## 🔧 고급 사용법

### 커스텀 백업 디렉토리

스크립트를 수정하여 백업 위치 변경:

```bash
# git_folder_consolidator.sh 의 147줄 수정
# Before:
local backup_dir="git_consolidation_backup_$(date +%Y%m%d_%H%M%S)"

# After:
local backup_dir="$HOME/backups/git_consolidation_$(date +%Y%m%d_%H%M%S)"
```

### 분석 기준 변경

최신 폴더 선택 기준을 변경하려면 `find_most_recent_folder` 함수 수정

### Alias 설정

편리한 사용을 위한 alias:

```bash
# ~/.zshrc 또는 ~/.bashrc에 추가
alias gitcon='~/bin/git_folder_consolidator.sh'
alias gitcon-safe='~/bin/git_folder_consolidator.sh --dry-run --backup'

# 사용
gitcon-safe ~/folder1 ~/folder2
```

## 📊 성능 정보

- **분석 속도**: 폴더당 약 1-2초 (Git 저장소 크기에 따라)
- **백업 시간**: 프로젝트 크기에 비례 (일반적으로 몇 초 ~ 몇 분)
- **메모리 사용**: 최소 (Bash 스크립트로 경량)

## 🎯 Best Practices

1. **항상 dry-run 먼저**: `--dry-run` 옵션으로 결과 미리 확인
2. **백업 필수**: 중요한 프로젝트는 반드시 `--backup` 사용
3. **절대 경로 사용**: 상대 경로보다 절대 경로 권장
4. **정리 전 확인**: uncommitted 변경사항과 stash 상태 점검
5. **단계적 접근**: 여러 프로젝트를 한 번에 처리하지 말고 하나씩

이 예시들을 참고하여 안전하고 효율적으로 Git 폴더를 관리하세요! 🚀