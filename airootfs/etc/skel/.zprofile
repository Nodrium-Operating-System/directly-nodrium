# Nodrium OS - zsh login kabuğu
#
# Canlı ISO'da TTY1'de KDE Plasma oturumu bu dosya üzerinden başlatılır.
# Bash sürümünde görevi ~/.bash_profile üstlenir; zsh onu okumaz, bu yüzden
# aynı dosya burada da kaynaklanır.
#
# DÜZELTME: .bash_profile içindeki koşul her oturumda sağlanıyor ve komut
# KDE'ye göre (startplasma-wayland). startx X sunucusunu tekrar kurmaya
# çalışıyor ve startxfce4 bulunmadığı için kullanıcı siyah ekranda kalıyordu.
if [ -z "$DISPLAY" ] && [ -z "$NODRIUM_DM_SESSION" ] && [ "$(tty)" = "/dev/tty1" ]; then
    export XDG_SESSION_TYPE=wayland
    export XDG_SESSION_DESKTOP=KDE
    export GDK_DISABLE_SANDBOXED_LOADER=1
    exec startplasma-wayland
fi
