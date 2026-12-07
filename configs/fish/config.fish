# ~/.config/fish/config.fish — MangaLofi
status is-interactive; or return

set -g fish_greeting
fish_add_path -g $HOME/.local/bin /usr/local/bin

set -gx EDITOR nano
set -gx BROWSER brave

# Warna sintaks (palet MangaLofi)
set -g fish_color_normal f3f0f7
set -g fish_color_command b39ddb
set -g fish_color_keyword e28743
set -g fish_color_param f3f0f7
set -g fish_color_quote a3b87a
set -g fish_color_redirection e2b05b
set -g fish_color_end e28743
set -g fish_color_error e4726f
set -g fish_color_comment 6f6b80
set -g fish_color_operator e28743
set -g fish_color_escape 7fbfb5
set -g fish_color_autosuggestion 5a566b
set -g fish_color_valid_path --underline
set -g fish_color_selection --background=2d283e
set -g fish_color_search_match --background=2d283e
set -g fish_pager_color_prefix e28743
set -g fish_pager_color_completion f3f0f7
set -g fish_pager_color_description 9e9ba8
set -g fish_pager_color_progress 9e9ba8
set -g fish_pager_color_selected_background --background=2d283e

# Singkatan berguna
abbr -a ll 'ls -lah'
abbr -a upd 'sudo dnf upgrade --refresh'
abbr -a ucv 'umbriel config validate'
abbr -a uout 'umbriel outputs'

if type -q starship
    starship init fish | source
end
