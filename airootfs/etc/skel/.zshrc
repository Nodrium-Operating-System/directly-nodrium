# Powerlevel10k temasını sistem genelinden çağırıyoruz
source /usr/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme

# Sizin kopyaladığınız özel tasarımı kalıcı olarak yüklüyoruz
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

# Otomatik tamamlamayı bağlıyoruz
source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh

# --- Nodrium OS ayarları (zsh uyumlu) ---
# NOT: ~/.bashrc doğrudan kaynaklanmaz; içindeki "shopt" bash'e özeldir ve
# zsh'de her kabuk açılışında hata verirdi. Aynı ayarlar burada zsh
# karşılıklarıyla tekrarlanır.

# Geçmiş
HISTSIZE=10000
HISTFILESIZE=20000
HISTCONTROL=ignoreboth
setopt APPEND_HISTORY
setopt HIST_IGNORE_DUPS

# Nodrium renkli prompt (p10k etkinse p10k kendi promptunu yönetir)
PS1='\[\033[1;34m\]✦ \[\033[1;34m\]\u@\h\[\033[0m\] \[\033[1;30m\]\w\[\033[0m\] \[\033[1;34m\]❯\[\033[0m\] '

# Alias'lar
alias ls='ls --color=auto'
alias ll='ls -lah'
alias la='ls -A'
alias l='ls -CF'
alias grep='grep --color=auto'
alias pacman='sudo pacman'
alias update='sudo pacman -Syu'
alias htop='htop --tree'
alias nodrium-info='cat /etc/os-release'
