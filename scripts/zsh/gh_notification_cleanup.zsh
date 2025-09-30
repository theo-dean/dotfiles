#!/bin/bash

# Script to automatically mark notifications for merged PRs as read
# Requires GitHub CLI (gh) to be installed and authenticated

gh_notifications_cleanup() {
    
    notifications_response=$(gh api notifications --paginate --slurp)
    notifications=$(echo "$notifications_response" | jq 'flatten | .[] | {id: .id, repository: .repository.full_name, url: .subject.url, title: .subject.title}')
    
    if [[ -z "$notifications" ]]; then
        log "No pull request notifications found."
        exit 0
    fi
    
    notification_ids=()
    echo "$notifications" | jq -c '.' | while read -r notification; do
        pr_url=$(echo "$notification" | jq -r '.url')
        pr_state=$(gh api "$pr_url" --jq '.state')
        pr_title=$(echo "$notification" | jq -r '.title')
        notification_id=$(echo "$notification" | jq -r '.id')
        repo=$(echo "$notification" | jq -r '.repository')

        if [[ "$pr_state" == "closed" ]]; then
            notification_ids+=("$notification_id")
        else
            echo "- Keeping notification for: PR #$pr_title in $repo"
        fi
    done
    
    echo "Deleting ${#notification_ids[@]} notifications..."
    if [[ ${#notification_ids[@]} -gt 0 ]]; then
        gh api "notifications/threads" -X DELETE -H "Content-Type: application/json" --input-json '{"notification_ids": ["'${notification_ids[@]}'"]}' --silent
        echo "✓ Deleted ${#notification_ids[@]} notifications"
    else
        echo "✓ No notifications to delete"
    fi
}

gh_notifications_cleanup