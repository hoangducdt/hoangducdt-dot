source /usr/share/cachyos-fish-config/cachyos-config.fish

if type -q starship
    starship init fish | source
    set -gx STARSHIP_CACHE ~/.cache/starship
    set -gx STARSHIP_CONFIG ~/.config/starship.toml
end
