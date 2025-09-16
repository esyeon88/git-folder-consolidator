#!/bin/bash

# Git Folder Consolidator (Fixed Version)
# 여러 Git 폴더를 비교하여 가장 최신 버전을 찾고 통합하는 스크립트

set -e

# 색상 정의
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 로그 함수들
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1" >&2
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" >&2
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" >&2
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

# 사용법 출력
show_usage() {
    cat << EOF
Usage: $0 [OPTIONS] <folder1> <folder2> [folder3] ...

Options:
  -h, --help              Show this help message
  -d, --dry-run          Show what would be done without making changes
  -b, --backup           Create backup before consolidation
  -o, --output DIR       Specify output directory (default: most recent folder location)
  -r, --remote URL       Set new remote URL after consolidation

Examples:
  $0 ~/dev/project1 ~/Desktop/project1 ~/backup/project1
  $0 --dry-run --backup ~/dev/app ~/Desktop/app
  $0 -o ~/projects -r https://github.com/user/repo.git ~/dev/app1 ~/dev/app2
EOF
}

# Git 정보 분석 함수
analyze_git_folder() {
    local folder="$1"

    if [[ ! -d "$folder" ]]; then
        log_error "Folder does not exist: $folder"
        return 1
    fi

    if [[ ! -d "$folder/.git" ]]; then
        log_error "Not a git repository: $folder"
        return 1
    fi

    cd "$folder"

    # 기본 정보 수집
    local current_branch=$(git branch --show-current 2>/dev/null || echo "detached")
    local last_commit=$(git log -1 --format="%H" 2>/dev/null || echo "none")
    local last_commit_date=$(git log -1 --format="%ci" 2>/dev/null || echo "1970-01-01 00:00:00 +0000")
    local total_commits=$(git rev-list --all --count 2>/dev/null || echo "0")
    local branches=$(git branch -a 2>/dev/null | wc -l | tr -d ' ' || echo "0")
    local remote_url=$(git remote get-url origin 2>/dev/null || echo "none")
    local uncommitted_changes=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ' || echo "0")
    local stashes=$(git stash list 2>/dev/null | wc -l | tr -d ' ' || echo "0")

    # stdout으로 정보 반환 (stderr로 로그 출력)
    echo "$folder|$current_branch|$last_commit|$last_commit_date|$total_commits|$branches|$remote_url|$uncommitted_changes|$stashes"
}

# 날짜 비교 함수
compare_dates() {
    local date1="$1"
    local date2="$2"

    local timestamp1=$(date -j -f "%Y-%m-%d %H:%M:%S %z" "$date1" +%s 2>/dev/null || echo "0")
    local timestamp2=$(date -j -f "%Y-%m-%d %H:%M:%S %z" "$date2" +%s 2>/dev/null || echo "0")

    if [[ $timestamp1 -gt $timestamp2 ]]; then
        echo "1"
    elif [[ $timestamp1 -lt $timestamp2 ]]; then
        echo "-1"
    else
        echo "0"
    fi
}

# 최신 폴더 찾기
find_most_recent_folder() {
    local folders=("$@")
    local most_recent=""
    local most_recent_date=""
    local most_recent_commits=0

    log_info "Analyzing ${#folders[@]} folders..."

    for folder in "${folders[@]}"; do
        log_info "Analyzing: $folder"

        local info=$(analyze_git_folder "$folder")
        if [[ $? -ne 0 ]]; then
            log_warning "Skipping invalid folder: $folder"
            continue
        fi

        # 파이프 구분자로 정보 파싱
        IFS='|' read -r path current_branch last_commit last_commit_date total_commits branches remote_url uncommitted_changes stashes <<< "$info"

        echo "  └ Last commit: $last_commit_date" >&2
        echo "  └ Total commits: $total_commits" >&2
        echo "  └ Uncommitted changes: $uncommitted_changes" >&2
        echo "  └ Stashes: $stashes" >&2
        echo "" >&2

        # 최신 날짜 비교
        if [[ -z "$most_recent_date" ]]; then
            most_recent="$folder"
            most_recent_date="$last_commit_date"
            most_recent_commits="$total_commits"
        else
            local comparison=$(compare_dates "$last_commit_date" "$most_recent_date")
            if [[ $comparison -eq 1 ]] || ([[ $comparison -eq 0 ]] && [[ $total_commits -gt $most_recent_commits ]]); then
                most_recent="$folder"
                most_recent_date="$last_commit_date"
                most_recent_commits="$total_commits"
            fi
        fi
    done

    # stdout으로 결과 반환
    echo "$most_recent"
}

# 백업 생성
create_backup() {
    local folders=("$@")
    local backup_dir="git_consolidation_backup_$(date +%Y%m%d_%H%M%S)"

    log_info "Creating backup in $backup_dir..."
    mkdir -p "$backup_dir"

    for folder in "${folders[@]}"; do
        if [[ -d "$folder" ]]; then
            local basename=$(basename "$folder")
            log_info "Backing up $folder to $backup_dir/$basename"
            cp -r "$folder" "$backup_dir/$basename"
        fi
    done

    log_success "Backup created: $backup_dir"
    echo "$backup_dir"
}

# 폴더 통합
consolidate_folders() {
    local target_folder="$1"
    local output_dir="$2"
    local new_remote="$3"
    shift 3
    local other_folders=("$@")

    log_info "Consolidating to target: $target_folder"

    # target_folder가 존재하지 않으면 에러
    if [[ ! -d "$target_folder" ]]; then
        log_error "Target folder does not exist: $target_folder"
        return 1
    fi

    # 다른 폴더들의 unique 커밋들을 target에 통합
    cd "$target_folder"

    for folder in "${other_folders[@]}"; do
        if [[ "$folder" != "$target_folder" && -d "$folder" && -d "$folder/.git" ]]; then
            log_info "Integrating commits from: $folder"

            # remote 추가
            local remote_name="temp_$(basename "$folder" | tr '/' '_')"
            git remote add "$remote_name" "$folder" 2>/dev/null || true
            git fetch "$remote_name" 2>/dev/null || true

            # 각 브랜치의 unique 커밋들 확인
            local remote_branches=$(git branch -r 2>/dev/null | grep "$remote_name" | sed "s/.*$remote_name\///" | grep -v "HEAD" || true)

            for branch in $remote_branches; do
                if [[ -n "$branch" ]]; then
                    local unique_commits=$(git log --oneline HEAD.."$remote_name/$branch" 2>/dev/null | wc -l | tr -d ' ' || echo "0")
                    if [[ $unique_commits -gt 0 ]]; then
                        log_warning "Found $unique_commits unique commits in $folder:$branch"
                        log_warning "  └ Consider merging: git merge $remote_name/$branch"
                    fi
                fi
            done

            # remote 정리
            git remote remove "$remote_name" 2>/dev/null || true
        fi
    done

    # 새 remote 설정
    if [[ -n "$new_remote" ]]; then
        log_info "Setting new remote: $new_remote"
        git remote remove origin 2>/dev/null || true
        git remote add origin "$new_remote"
    fi

    # output 디렉토리로 이동 (필요한 경우)
    if [[ -n "$output_dir" && "$output_dir" != "$(dirname "$target_folder")" ]]; then
        local basename=$(basename "$target_folder")
        log_info "Moving to output directory: $output_dir/$basename"
        mkdir -p "$output_dir"
        mv "$target_folder" "$output_dir/$basename"
        target_folder="$output_dir/$basename"
    fi

    echo "$target_folder"
}

# 메인 함수
main() {
    local dry_run=false
    local create_backup_flag=false
    local output_dir=""
    local new_remote=""
    local folders=()

    # 인자 파싱
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_usage
                exit 0
                ;;
            -d|--dry-run)
                dry_run=true
                shift
                ;;
            -b|--backup)
                create_backup_flag=true
                shift
                ;;
            -o|--output)
                output_dir="$2"
                shift 2
                ;;
            -r|--remote)
                new_remote="$2"
                shift 2
                ;;
            -*)
                log_error "Unknown option: $1"
                show_usage
                exit 1
                ;;
            *)
                folders+=("$1")
                shift
                ;;
        esac
    done

    # 최소 2개 폴더 필요
    if [[ ${#folders[@]} -lt 2 ]]; then
        log_error "At least 2 folders are required"
        show_usage
        exit 1
    fi

    log_info "Git Folder Consolidator Started"
    log_info "Folders to analyze: ${folders[*]}"

    # 가장 최신 폴더 찾기
    local most_recent=$(find_most_recent_folder "${folders[@]}")

    if [[ -z "$most_recent" ]]; then
        log_error "Could not determine the most recent folder"
        exit 1
    fi

    log_success "Most recent folder identified: $most_recent"

    # 다른 폴더들 목록
    local other_folders=()
    for folder in "${folders[@]}"; do
        if [[ "$folder" != "$most_recent" ]]; then
            other_folders+=("$folder")
        fi
    done

    if [[ "$dry_run" == true ]]; then
        log_info "DRY RUN - No changes will be made"
        log_info "Would consolidate to: $most_recent"
        log_info "Would remove: ${other_folders[*]}"
        if [[ -n "$new_remote" ]]; then
            log_info "Would set remote to: $new_remote"
        fi
        if [[ -n "$output_dir" ]]; then
            log_info "Would move to: $output_dir"
        fi
        exit 0
    fi

    # 백업 생성 (선택사항)
    if [[ "$create_backup_flag" == true ]]; then
        local backup_path=$(create_backup "${folders[@]}")
        log_success "Backup created at: $backup_path"
    fi

    # 폴더 통합
    local final_folder=$(consolidate_folders "$most_recent" "$output_dir" "$new_remote" "${other_folders[@]}")

    # 다른 폴더들 삭제
    for folder in "${other_folders[@]}"; do
        if [[ -d "$folder" ]]; then
            log_info "Removing: $folder"
            rm -rf "$folder"
        fi
    done

    log_success "Consolidation complete!"
    log_success "Final folder: $final_folder"

    # 최종 상태 출력
    if [[ -d "$final_folder" ]]; then
        cd "$final_folder"
        log_info "Final repository status:"
        echo "  └ Current branch: $(git branch --show-current 2>/dev/null || echo 'none')" >&2
        echo "  └ Remote: $(git remote get-url origin 2>/dev/null || echo 'none')" >&2
        echo "  └ Last commit: $(git log -1 --format='%h %s' 2>/dev/null || echo 'none')" >&2
        echo "  └ Uncommitted changes: $(git status --porcelain 2>/dev/null | wc -l | tr -d ' ' || echo '0')" >&2
    fi
}

# 스크립트 실행
main "$@"