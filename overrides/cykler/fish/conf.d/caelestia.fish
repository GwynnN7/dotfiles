function fish_greeting
    echo -ne '\x1b[38;5;16m'  # Set colour to primary
    echo '     ______           __          __  _       '
    echo '    / ____/___ ____  / /__  _____/ /_(_)___ _ '
    echo '   / /   / __ `/ _ \/ / _ \/ ___/ __/ / __ `/ '
    echo '  / /___/ /_/ /  __/ /  __(__  ) /_/ / /_/ /  '
    echo '  \____/\__,_/\___/_/\___/____/\__/_/\__,_/   '
    set_color normal
    fastfetch --key-padding-left 5
end

if status is-interactive
    # Custom colours
    if test -f ~/.local/state/caelestia/sequences.txt
        command cat ~/.local/state/caelestia/sequences.txt 2>/dev/null
    end

    alias c='cd ~/Projects/caelestia && y'
end
