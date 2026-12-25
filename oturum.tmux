#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# tmux-oturum: prefix + @oturum-tus (varsayılan g) yerel makinenin, Tailscale'deki ve @oturum-makineler'deki makinelerin oturumlarını açılır pencerede listeler.
DIZIN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

secenek() {
    local deger
    deger=$(tmux show-option -gqv "$1")
    echo "${deger:-$2}"
}

tmux bind-key "$(secenek @oturum-tus g)" display-popup -E -d '#{pane_current_path}' \
    -w "$(secenek @oturum-genislik 90%)" -h "$(secenek @oturum-yukseklik 75%)" "$DIZIN/scripts/oturum"

# Kayda biten komutlar da girer; kullanıcının aynı seçenekteki kendi kancası ardından koşar. Ayar yeniden okununca iç içe geçmez
KANCA=$(tmux show-option -gqv @resurrect-hook-post-save-layout)
[[ $KANCA == *oturum_tamamla* ]] \
    || tmux set-option -g @resurrect-hook-post-save-layout "oturum_tamamla() { '$DIZIN/scripts/oturum' tamamla \"\$1\"; ${KANCA:-:} \"\$1\"; }; oturum_tamamla"

# Oturum kapanınca (Ctrl-D ile son kabuk çıkınca) istemci ayrılıp kabuğa düşmez, bir önceki oturuma geçer. tmux 3.4+;
# başka oturum yoksa tmux yine ayrılır.
[ "$(secenek @oturum-onceye-don on)" = on ] && tmux set-option -g detach-on-destroy previous
