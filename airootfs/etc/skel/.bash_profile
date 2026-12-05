if [ -z "$WAYLAND_DISPLAY" ] && [ "$XDG_VTNR" = "1" ]; then
    export XDG_SESSION_TYPE=wayland
    export XDG_SESSION_DESKTOP=KDE
    export GDK_DISABLE_SANDBOXED_LOADER=1
    SESSION="kde"
    [ -f /etc/nodrium/selected-de ] && SESSION=$(cat /etc/nodrium/selected-de | tr -d '[:space:]')
    case "$SESSION" in
        kde|plasma)  exec startplasma-wayland ;;
        lxqt)        exec startlxqt ;;
        *)           exec startplasma-wayland ;;
    esac
fi
