# Script to automatically mark notifications for merged PRs as read
# Requires GitHub CLI (gh) to be installed and authenticated

gh_notifications_cleanup() {
    emulate -L zsh

    local response prs id url repo title state
    local -a done_ids
    local -i failed=0 skipped=0

    response=$(gh api "notifications?all=true" --paginate --slurp) || {
        print -u2 "Failed to fetch notifications."
        return 1
    }

    prs=$(print -r -- "$response" | jq -r 'flatten | .[] | select(.subject.type == "PullRequest" and .subject.url != null) | [.id, .subject.url, .repository.full_name, .subject.title] | @tsv')

    if [[ -z $prs ]]; then
        print "No pull request notifications found."
        return 0
    fi

    while IFS=$'\t' read -r id url repo title; do
        state=$(gh api "$url" --jq 'if .merged then "merged" else .state end' 2>/dev/null)
        case $state in
            merged|closed)
                done_ids+=("$id")
                print -r -- "✓ $state: $repo — $title"
                ;;
            open)
                print -r -- "- Keeping: $repo — $title"
                ;;
            *)
                (( skipped++ ))
                print -r -- "? Couldn't check: $repo — $title"
                ;;
        esac
    done <<< "$prs"

    if (( ${#done_ids} == 0 )); then
        print "\nNo notifications to clear."
        return 0
    fi

    print "\nClearing ${#done_ids} notifications..."
    for id in $done_ids; do
        gh api -X DELETE "notifications/threads/$id" --silent || (( failed++ ))
    done

    print "✓ Cleared $(( ${#done_ids} - failed )) notifications"
    (( failed )) && print -u2 "✗ $failed could not be cleared"
    (( skipped )) && print "$skipped PRs could not be checked and were left alone"
    return 0
}
