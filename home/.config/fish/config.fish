source /usr/share/cachyos-fish-config/cachyos-config.fish

# overwrite greeting
# potentially disabling fastfetch
#function fish_greeting
#    # smth smth
#end

function fastfetch --wraps=fastfetch
    # -L: ảnh trong thư mục là symlink vào dotfiles, "-type f" thường sẽ bỏ qua chúng.
    set -l logos (find -L ~/.config/fastfetch/logo -maxdepth 1 -type f \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" -o -iname "*.gif" -o -iname "*.icon" \))
    if test (count $logos) -gt 0
        set -l chosen (printf "%s\n" $logos | shuf -n 1)
        set -gx FF_LOGO "$chosen"
        command fastfetch --logo-type kitty --logo "$chosen" --logo-height 18 $argv
    else
        set -e FF_LOGO
        command fastfetch $argv
    end
end

if type -q starship
    starship init fish | source
    set -gx STARSHIP_CACHE ~/.cache/starship
    set -gx STARSHIP_CONFIG ~/.config/starship.toml
end
