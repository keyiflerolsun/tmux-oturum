# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# tmux-oturum zsh'ta ctrl-g ile (tmux içinde de dışında da). ~/.zshrc: source ~/.tmux/plugins/tmux-oturum/oturum.zsh
_oturum_betik=${${(%):-%x}:A:h}/scripts/oturum
# Girdi terminalin kendi adıyla ($TTY, /dev/pts/N) ve okuma-yazma: tmux istemcisi /dev/tty adıyla açılmış girdide "can't use
# /dev/tty" deyip duruyor, sunucu ekranı istemcinin girdisine yazdığından salt okunur girdide bağlanıp hiçbir şey çizmiyor
oturum-sec() { "$_oturum_betik" <>"$TTY"; zle reset-prompt; }
zle -N oturum-sec
bindkey '^G' oturum-sec

# Bölmenin son komutu: bitince süreç listesinden silinir, tmux-resurrect kaydına buradan girer (kayit.sh tamamla). Boşlukla başlayan
# komut zsh geçmişindeki gibi saklanmaz. Sondaki ";" tmux için komut ayırıcısıdır, kaçırılır
_oturum_son_komut() {
    [[ $1 == [[:space:]]* || $1 == *[[:cntrl:]]* ]] && return
    tmux set-option -p -t "$TMUX_PANE" @oturum-son-komut "${1/%;/\\;}" 2>/dev/null
}
[[ -n $TMUX_PANE ]] && autoload -Uz add-zsh-hook && add-zsh-hook preexec _oturum_son_komut
