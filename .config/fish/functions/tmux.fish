# Version bridge for tmux, added 2026-07-24.
#
# tmux's client/server protocol can change between minor versions, so a client
# from one minor release may reach an older server far enough for commands like
# `tmux ls` to work while anything needing a terminal fails with:
#
#     open terminal failed: not a terminal
#
# That happened on 2026-07-24, when Homebrew upgraded tmux to 3.7b while a 3.5a
# server was still running on the default socket. This dispatches to a client
# binary matching the running server when that gap appears.
#
# Only major.minor is compared. Patch letters (3.7b vs 3.7c) do not change the
# protocol, and treating them as a mismatch used to break tmux entirely after a
# routine `brew upgrade` -- which is exactly what happened on 2026-09-16.
function tmux --wraps tmux --description 'Use a tmux client matching the running server'
    set -l real (command -v tmux)
    if test -z "$real"
        echo "tmux: no tmux binary on PATH" >&2
        return 127
    end

    set -l client ($real -V | string replace 'tmux ' '')
    set -l server ($real display-message -p '#{version}' 2>/dev/null)

    # No server running (or it did not answer): nothing to bridge to.
    if test -z "$server"
        $real $argv
        return $status
    end

    # Compare only major.minor; fall back to the full string if either version
    # is not in the expected N.N form (e.g. a "next-" build).
    set -l cmaj (string match -r '^\d+\.\d+' -- $client)
    set -l smaj (string match -r '^\d+\.\d+' -- $server)
    if test -z "$cmaj" -o -z "$smaj"
        set cmaj $client
        set smaj $server
    end

    if test "$cmaj" != "$smaj"
        set -l bridge $HOME/.local/bin/tmux$server
        if test -x $bridge
            $bridge $argv
            return $status
        end
        echo "tmux: server is $server but client is $client, and $bridge is missing." >&2
        echo "      Old sessions are unreachable until a $server client exists." >&2
        return 1
    end

    $real $argv
end
