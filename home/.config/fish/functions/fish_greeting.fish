function fish_greeting
    if status is-interactive
        if type -q fastfetch
            fastfetch
        end
    end
end
