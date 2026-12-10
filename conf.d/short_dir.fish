function __short_dir --on-event fish_prompt
    set -l name (basename -- $PWD)
    test "$PWD" = "$HOME"; and set name '~'

    if test $COLUMNS -lt 100
        set name (string sub -l 4 -- $name)
    end

    set -gx SHORT_DIR $name
end
