#!/bin/sh
# Nodrium OS - X11 oturumu
# Tek masaüstü: KDE Plasma.
# Önceden burada "exec startxfce4" vardı ama XFCE paketi hiç kurulmuyor;
# bu yüzden startx her seferinde "startxfce4: command not found" ile
# kullanıcıyı siyah ekranda bırakıyordu.
if [ -x /usr/bin/plasma-x11 ]; then
    exec startplasma-x11
fi
exec startkdeplasmawayland