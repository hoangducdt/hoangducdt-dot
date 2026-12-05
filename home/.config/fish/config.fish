source /usr/share/cachyos-fish-config/cachyos-config.fish

# overwrite greeting
# potentially disabling fastfetch
#function fish_greeting
#    # smth smth
#end

function fastfetch --wraps=fastfetch
    # logo: one at random among your images in ~/.config/fastfetch/logo and the shell's animated ones
    # (~/.cache/hoangducdt/fetch-logos: CachyOS, niri and its own shapes, in the theme's colours);
    # none → fastfetch's built-in logo. -L: an image that is a symlink is not skipped by "-type f".
    set -l logos (find -L ~/.config/fastfetch/logo ~/.cache/hoangducdt/fetch-logos -maxdepth 1 -type f \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" -o -iname "*.gif" -o -iname "*.icon" \) 2>/dev/null)
    if test (count $logos) -gt 0
        set -l chosen (printf "%s\n" $logos | shuf -n 1)
        set -gx FF_LOGO "$chosen"
        # an animated GIF moves only when kitty draws it itself (kitten icat)
        if string match -qi '*.gif' -- $chosen; and type -q kitten
            command fastfetch --logo-type kitty-icat --logo "$chosen" --logo-height 18 --logo-width 36 $argv
        else
            command fastfetch --logo-type kitty --logo "$chosen" --logo-height 18 $argv
        end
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
