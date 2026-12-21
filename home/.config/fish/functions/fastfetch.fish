function fastfetch --wraps=fastfetch
    set -l logos (find -L ~/.config/fastfetch/logo ~/.cache/hoangducdt/fetch-logos -maxdepth 1 -type f \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" -o -iname "*.gif" -o -iname "*.icon" \) 2>/dev/null)
    if test (count $logos) -gt 0
        set -l chosen (printf "%s\n" $logos | shuf -n 1)
        set -gx FF_LOGO "$chosen"
        if string match -qi '*.gif' -- $chosen; and type -q kitten
            env HD_KITTEN=(command -s kitten) PATH=$HOME/.local/share/hoangducdt-dot/fetch:(string join : $PATH) fastfetch --logo-type kitty-icat --logo "$chosen" --logo-height 18 --logo-width 36 $argv
        else
            command fastfetch --logo-type kitty --logo "$chosen" --logo-height 18 $argv
        end
    else
        set -e FF_LOGO
        command fastfetch $argv
    end
end

