# Nodrium OS - .bashrc
# Nodrium renkleri ve karşılama

# Eğer interaktif değilse çık
[[ $- != *i* ]] && return

# Renkli prompt
PS1='\[\033[1;34m\]✦ \[\033[1;34m\]\u@\h\[\033[0m\] \[\033[1;30m\]\w\[\033[0m\] \[\033[1;34m\]❯\[\033[0m\] '

# Aliaslar
alias ls='ls --color=auto'
alias ll='ls -lah'
alias la='ls -A'
alias l='ls -CF'
alias grep='grep --color=auto'
alias pacman='sudo pacman'
alias update='sudo pacman -Syu'
alias htop='htop --tree'

# Nodrium komutları
# NOT: eski nodrium-* araçları (tema yöneticisi, güncelleme, hoş geldin,
# donanım algılama, tarayıcı) kaldırıldı; onlara ait alias'lar da buradan
# silindi, yoksa her terminal açılışında "komut bulunamadı" hatası verirdi.
alias nodrium-info='cat /etc/os-release'

# History
HISTSIZE=10000
HISTFILESIZE=20000
HISTCONTROL=ignoreboth
shopt -s histappend