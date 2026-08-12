# `$0` summarises instance counts and memory for top-level nvim, gopls, and
# claude processes.

set -o errexit

main() {
    show_stats "nvim" "nvim"
    show_stats "gopls" "gopls"
    show_stats "claude" "claude"
}

show_stats() {
    label="$1"
    name="$2"

    all_pids=$(pgrep --exact "$name" 2>/dev/null || true)
    if [ -z "$all_pids" ]; then
        printf "%-10s 0 instances\n" "${label}:"
        return
    fi

    pid_list=$(echo "$all_pids" | paste --serial --delimiters=,)

    # Filter to processes whose parent is not also in the matched set.
    top_pids=$(
        ps \
            --no-headers \
            --format pid,ppid \
            --pid "$pid_list" \
        | awk -v pids="$pid_list" '
            BEGIN { n = split(pids, a, ","); for (i = 1; i <= n; i++) { known[a[i]] = 1 } }
            { if (!known[$2]) { print $1 } }
        '
    )

    if [ -z "$top_pids" ]; then
        printf "%-10s 0 instances\n" "${label}:"
        return
    fi

    count=$(echo "$top_pids" | wc --lines)
    total_kb=$(
        ps \
            --no-headers \
            --format rss \
            --pid "$pid_list" \
        | awk '{s += $1} END {print s + 0}'
    )
    total_mb=$(( total_kb / 1024 ))

    printf "%-10s %d instance(s), %dMB\n" "${label}:" "$count" "$total_mb"
}

main
