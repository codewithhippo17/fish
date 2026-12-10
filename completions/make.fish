# Local override for campusplusplus Makefile arg completion.
# Keeps stock make target completion, but completes known VAR= values.

function __campus_make_dir --argument-names argv
    set -l directory (string replace -rf '^make .*(-C ?|--directory(=| +))([^ ]*) .*$' '$3' -- $argv)
    or set directory .
    echo $directory
end

function __campus_makefile --argument-names argv
    set -l file (string replace -rf '^make .*(-f ?|--file(=| +))([^ ]*) .*$' '$3' -- $argv)
    if test -n "$file"
        echo $file
    else
        echo Makefile
    end
end

function __campus_make_has_interface --argument-names dir mk
    # Only activate for our repo's Makefile interface.
    test -f "$dir/$mk"; or return 1
    command grep -q '^GEN_SERVICES' "$dir/$mk" 2>/dev/null; and return 0
    command grep -q 'topic=<target|all>' "$dir/$mk" 2>/dev/null; and return 0
    return 1
end

function __campus_make_targets --argument-names dir mk
    # Prefer documented targets (##) to avoid noisy file targets.
    command awk -F: '/^[a-zA-Z0-9_.-]+:.*##/ {print $1}' "$dir/$mk" 2>/dev/null
end

function __campus_make_services --argument-names dir mk
    set -l svc (command sed -n 's/^SERVICES[[:space:]]*=[[:space:]]*//p' "$dir/$mk" 2>/dev/null | head -1)
    if test -n "$svc"
        string split ' ' -- $svc
    else
        printf '%s\n' identity housing
    end
end

function __campus_make_compose_services --argument-names dir
    if command -q docker
        command docker compose -f "$dir/infra/compose/docker-compose.yml" config --services 2>/dev/null
    end
end

function __campus_make_target --argument-names cmdline
    # First non-option, non-assignment token after `make` is the target.
    for t in (string split ' ' -- $cmdline)
        switch $t
            case make '' ' -*' '*=*'
                continue
            case '*'
                echo $t
                return 0
        end
    end
    return 1
end

function __campus_make_var_names --argument-names target
    switch $target
        case help
            printf '%s\n' topic=
        case build
            printf '%s\n' profile=
        case up
            printf '%s\n' profile= build=
        case down
            printf '%s\n' profile= volumes= images=
        case logs
            printf '%s\n' profile= s= tail=
        case ps
            printf '%s\n' profile=
        case shell run
            printf '%s\n' s= profile= cmd=
        case restart
            printf '%s\n' profile= s=
        case test
            printf '%s\n' target=
        case gen
            printf '%s\n' target= service= check= lint= breaking=
        case migrate
            printf '%s\n' service= action= step=
        case db
            printf '%s\n' service= action= table= query=
        case seed seed-docker
            printf '%s\n' service=
        case scheduler
            printf '%s\n' mode= CAMPUS= NMAX= SUPERVISOR_ID=
        case docs
            printf '%s\n' mode=
        case audit
            printf '%s\n' AUDIT_ARGS=
        case secrets
            printf '%s\n' JWT_BITS=
        case '*'
            return 1
    end
end

function __campus_make_var_values --argument-names var dir mk cmdline
    switch $var
        case topic TOPIC
            __campus_make_targets $dir $mk
            echo all
        case service SERVICE
            __campus_make_services $dir $mk
        case action ACTION
            if string match -q '* db *' -- " $cmdline "
                printf '%s\n' shell dbs tables describe query
            else
                printf '%s\n' up down version
            end
        case profile svc
            printf '%s\n' all identity housing infra seed gateway monitoring scheduler frontend
        case target
            if string match -q '* gen *' -- " $cmdline "
                printf '%s\n' all go ts proto
            else
                printf '%s\n' all go ts gateway platform identity housing
            end
        case mode
            printf '%s\n' dry write daemon serve build
        case build volumes images check lint breaking
            printf '%s\n' 0 1
        case step
            printf '%s\n' 1 2 3
        case s
            set -l svcs (__campus_make_compose_services $dir)
            if test -n "$svcs"
                printf '%s\n' $svcs
            else
                printf '%s\n' postgres identity identity-migrate identity-seed housing housing-migrate housing-seed api-gateway nginx frontend prometheus grafana
            end
        case CAMPUS
            printf '%s\n' rabat
        case '*'
            return 1
    end
end

# Keep stock target function available when this file overrides make.fish.
function __fish_print_make_targets --argument-names directory file
    set -lx LC_ALL C
    set -l makeflags -C $directory
    if test -n "$file"
        set -a makeflags -f $file
    end
    if make --version 2>/dev/null | string match -q 'GNU*'
        make $makeflags -pRrq : 2>/dev/null |
            command awk -F: -v 'bs_regex=\\\\\\\\' '/^# Files/,/^# Finished Make data base/ {
                if ($1 == "# Not a target") skip = 1;
                if ($1 !~ "^[#.\\t]" && !is_continuation ) {
                    if (!skip) print $1;
                    skip = 0
                }
                is_continuation = $0 ~ "^([^#]*[^#" bs_regex "])?(" bs_regex bs_regex ")*" bs_regex "$";
            }' 2>/dev/null
    else
        make $makeflags -d g1 -rn >/dev/null 2>| command awk -F, '/^#\*\*\* Input graph:/,/^$/ {if ($1 !~ "^#... ") {gsub(/# /,"",$1); print $1}}' 2>/dev/null
    end
end

function __fish_complete_make_targets
    set -l directory (string replace -rf '^make .*(-C ?|--directory(=| +))([^ ]*) .*$' '$3' -- $argv)
    or set directory .
    set -l file (string replace -rf '^make .*(-f ?|--file(=| +))([^ ]*) .*$' '$3' -- $argv)
    __fish_print_make_targets $directory $file
end

function __campus_complete_make
    set -l cmdline (commandline -p)
    set -l dir (__campus_make_dir "$cmdline")
    set -l mk (__campus_makefile "$cmdline")
    set -l token (commandline -ct)

    if string match -q '*=*' -- $token
        set -l var (string split -m 1 = -- $token)[1]
        if __campus_make_has_interface $dir $mk
            set -l vals (__campus_make_var_values $var $dir $mk "$cmdline")
            if test $status -eq 0 -a -n "$vals"
                printf '%s\n' $vals | while read -l v
                    test -n "$v"; and echo "$var=$v"
                end
                return
            end
        end
        # Fallback: stock behavior (targets as values) for unknown vars / other repos.
        __fish_complete_make_targets $cmdline | while read -l v
            test -n "$v"; and echo "$var=$v"
        end
        return
    end

    # Non-assignment: decide if we're completing the target name or an arg name.
    set -l args
    for t in (string split ' ' -- $cmdline)
        switch $t
            case make '' '-*' '*=*'
                continue
            case '*'
                set -a args $t
        end
    end

    set -l completing_target 1
    if test (count $args) -gt 1
        set completing_target 0
    else if test (count $args) -eq 1
        # If the lone arg is not the current token, it's an already-chosen target.
        if test "$args[1]" != "$token"
            set completing_target 0
        end
    end

    if __campus_make_has_interface $dir $mk
        if test $completing_target -eq 1
            set -l t (__campus_make_targets $dir $mk)
            if test -n "$t"
                printf '%s\n' $t
                return
            end
        else
            # Completing an argument name for a known target (e.g. `topic=`).
            set -l target $args[1]
            set -l names (__campus_make_var_names $target)
            if test -n "$names"
                printf '%s\n' $names
            end
            # Also offer targets as fallback? no — args here are VAR= names.
            return
        end
    end
    __fish_complete_make_targets $cmdline
end

complete -e -c make
complete -c make -s f -d "Use file as makefile" -r
complete -x -c make -s C -l directory -x -a "(__fish_complete_directories (commandline -ct))" -d "Change directory"
complete -c make -s d -d "Debug mode"
complete -c make -s e -d "Environment before makefile"
complete -c make -s i -d "Ignore errors"
complete -x -c make -s I -d "Search directory for makefile" -a "(__fish_complete_directories (commandline -ct))"
complete -f -c make -s j -d "Number of concurrent jobs (no argument means no limit)"
complete -c make -s k -d "Continue after an error"
complete -c make -s l -d "Start when load drops"
complete -c make -s n -d "Do not execute commands"
complete -c make -s o -r -d "Ignore specified file"
complete -c make -s p -d "Print database"
complete -c make -s q -d "Question mode"
complete -c make -s r -d "Eliminate implicit rules"
complete -c make -s s -d "Quiet mode"
complete -c make -s S -d "Don't continue after an error"
complete -c make -s t -d "Touch files, don't run commands"
complete -c make -s v -d "Display version and exit"
complete -c make -s w -d "Print working directory"
complete -c make -s W -r -d "Pretend file is modified"

complete -c make -n 'commandline -ct | string match -q "*=*"' -a "(__campus_complete_make)" -d Value
complete -f -c make -n 'commandline -ct | not string match -q "*=*"' -a "(__campus_complete_make)" -d Arg
