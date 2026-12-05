source /usr/share/cachyos-fish-config/cachyos-config.fish

# overwrite greeting
# potentially disabling fastfetch
#function fish_greeting
#    # smth smth
#end

# fastfetch (logo động theo theme): functions/fastfetch.fish

if type -q starship
    starship init fish | source
    set -gx STARSHIP_CACHE ~/.cache/starship
    set -gx STARSHIP_CONFIG ~/.config/starship.toml
end
