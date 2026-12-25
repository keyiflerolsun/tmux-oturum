#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# Liste sırası ve biçimi sahte makinelerle (sahte/: tmux, ssh, tailscale, uname): yerel önce, makine adı ilk satırda, "+" ve onay
# satırı başta, son kullanılan oturum üstte, pencereleri altında; yerelde kayıtlı (açık
# olmayan) oturumlar en altta, yeniden eskiye. Kapalı ve Windows makine listede yok; tmux'suz makine satırsız, yanıt vermeyen
# makine listeyi süresinden (2 sn) uzun bekletmez ve başlıkta sayılır.
cd "$(dirname "$0")" || exit 1
beklenen='laptop  + yeni oturum  ctrl-f: dizin seç
        notlar   1 pencere
        └ 1 zsh •
        blog     2 pencere
        ├ 1 nvim •
        └ 2 zsh
        eski     2 pencere  ↺ kayıtlı 23.11 18:46
        deneme   1 pencere  ↺ kayıtlı 21.11 22:07
ev-pc   ! Tailscale onayı bekliyor  enter: onayla
nas     + yeni oturum  ctrl-f: dizin seç
        yedek    1 pencere
        └ 1 borg •
pi      + yeni oturum  ctrl-f: dizin seç
vps     + yeni oturum  ctrl-f: dizin seç
        web      2 pencere  ● bağlı
        ├ 1 logs •
        └ 2 deploy'
gecici=$(mktemp -d)
trap 'rm -rf "$gecici"' EXIT
# resurrect kayıtları: açık "blog" listede yok; "eski" en yeni kaydından (2 pencere), "deneme" yalnız eski dosyada
kayit=$gecici/.local/share/tmux/resurrect
mkdir -p "$kayit"
printf 'pane\teski\t1\t1\t:*\t1\t\t:/tmp\t1\tzsh\t:\nwindow\teski\t1\t:a\t1\t:*\tx\t:\n' > "$kayit/tmux_resurrect_20261121T220745.txt"
printf 'pane\tdeneme\t1\t1\t:*\t1\t\t:/tmp\t1\tzsh\t:\nwindow\tdeneme\t1\t:a\t1\t:*\tx\t:\n' >> "$kayit/tmux_resurrect_20261121T220745.txt"
printf 'window\teski\t1\t:a\t1\t:*\tx\t:\nwindow\teski\t2\t:b\t0\t:-\tx\t:\nwindow\tblog\t1\t:a\t1\t:*\tx\t:\n' > "$kayit/tmux_resurrect_20261123T184621.txt"
export OTURUM_HATA=$gecici/hata
bas=$(date +%s)
cikti=$(PATH="$PWD/sahte:$PATH" HOME=$gecici XDG_DATA_HOME= XDG_RUNTIME_DIR=$gecici LC_ALL=C.UTF-8 ../scripts/oturum liste | cut -f2 | sed 's/\x1b\[[0-9;]*m//g')
sure=$(($(date +%s) - bas))
[[ $cikti == "$beklenen" ]] || {
    diff <(echo "$beklenen") <(echo "$cikti"); exit 1
}
((sure <= 4)) || {
    echo "liste $sure sn sürdü, yanıt vermeyen makine beklenmemeli"; exit 1
}
[[ $(< "$OTURUM_HATA") == kutu ]] || {
    echo "yanıt vermeyenler: $(< "$OTURUM_HATA"), beklenen kutu"; exit 1
}
bas=$(PATH="$PWD/sahte:$PATH" LC_ALL=C.UTF-8 ../scripts/oturum baslik | sed 's/\x1b\[[0-9;]*m//g' | sed -n 3p)
[[ $bas == '✗ 1 makine yanıt vermedi: kutu  ctrl-t yeniden dene' ]] || {
    echo "başlık: $bas"; exit 1
}
# Arama alanı (3.): makine adı her satırda, "nas" yazınca nas'ın bütün satırları kalır
arama=$(PATH="$PWD/sahte:$PATH" HOME=$gecici XDG_DATA_HOME= XDG_RUNTIME_DIR=$gecici LC_ALL=C.UTF-8 ../scripts/oturum liste | cut -f3 \
    | sed 's/\x1b\[[0-9;]*m//g' | awk '$1 == "nas"' | wc -l)
[[ $arama == 3 ]] || {
    echo "arama alanında nas satırı $arama, beklenen 3"; exit 1
}
# Gerçek tmux, ayrı sunucu: adında tırnak olan oturum ve dizin; uzun bölmenin önizlemesi son satırları gösterir
if command -v tmux > /dev/null; then
    unset TMUX
    export TMUX_TMPDIR=$gecici
    trap 'tmux kill-server 2>/dev/null; rm -rf "$gecici"' EXIT
    mkdir "$gecici/Ali'nin işi"
    : > "$gecici/Ali'nin işi/dosya"
    [[ $(../scripts/oturum onizle "yerel|dizin|$gecici/Ali'nin işi") == *dosya* ]] || {
        echo "tırnaklı dizin önizlenmedi"; exit 1
    }
    tmux -f /dev/null new-session -d -x 80 -y 50 -s "Ali'nin" 'seq -f "satır %g" 40; exec sleep 60'
    for _ in {1..30}; do
        [[ $(tmux capture-pane -p -t "=Ali'nin:") == *"satır 40"* ]] && break
        sleep 0.1
    done
    onizleme=$(FZF_PREVIEW_LINES=20 ../scripts/oturum onizle "yerel|=Ali'nin" | grep -a satır)
    [[ $(head -1 <<< "$onizleme") == *"satır 21"* && $(tail -1 <<< "$onizleme") == *"satır 40"* ]] || {
        echo "önizleme: $onizleme"; exit 1
    }
    # Kapatma onay ister: boş yanıt dokunmaz, e kapatır
    kapat() { (
        sleep 0.5
        printf '%s\n' "$1"
        sleep 0.5
    ) | script -qec "../scripts/oturum kapat \"yerel|=Ali'nin\"" /dev/null > /dev/null; }
    kapat ''
    tmux has-session -t "=Ali'nin" 2> /dev/null || {
        echo "onaysız kapandı"; exit 1
    }
    kapat e
    tmux has-session -t "=Ali'nin" 2> /dev/null && {
        echo "tırnaklı oturum kapanmadı"; exit 1
    }
    # Sunucu kapalıyken kayıttan kurma (açılıştan sonraki hâl): kayıtlı program her bölmede yeniden başlar
    tmux kill-server 2> /dev/null
    mkdir -p "$gecici/bin"
    printf '#!/bin/sh\necho "$*" >> "%s/kosan"\n' "$gecici" > "$gecici/bin/program"
    chmod +x "$gecici/bin/program"
    # Satır başına bir pencere: listedeki iki sözcüklü girdi (1, 2), aynı programın listede olmayan komutu (3, 4), bölmenin kendi
    # komutu olmayan alt süreç (5, 6), çıplak kabuk (7)
    echo "set -g @resurrect-processes 'baska \"program izle\"'" > "$gecici/.tmux.conf"
    {
        n=0
        while IFS='|' read -r program komut; do
            n=$((n + 1))
            printf 'pane\tis\t%d\t1\t:*\t1\t\t:/tmp\t1\t%s\t:%s\nwindow\tis\t%d\t:p%d\t1\t:*\tx\t:\n' "$n" "$program" "$komut" "$n" "$n"
        done
    } > "$kayit/tmux_resurrect_20261124T090000.txt" <<- 'KAYIT'
	program|program izle bir
	program|program izle
	program|program izle-sil
	program|program sil Enter;
	sh|program kabuktan
	claude|uv run sunucu
	sh|sh
	KAYIT
    (
        export HOME=$gecici XDG_DATA_HOME='' XDG_CONFIG_HOME='' SHELL=/bin/sh PATH="$gecici/bin:$PATH"
        calistir() {
            shift
            bash -c "$*"
        }
        . ../scripts/kayit.sh
        kur yerel is 2> /dev/null
    )
    ekran() { tmux capture-pane -p -t "=is:$1"; }
    for _ in {1..50}; do
        [[ $(sort "$gecici/kosan" 2> /dev/null) == $'izle\nizle bir' && $(ekran 4) == *"program sil Enter;"* ]] && break
        sleep 0.1
    done
    [[ $(sort "$gecici/kosan" 2> /dev/null) == $'izle\nizle bir' ]] || {
        echo "listedeki komutlar koşmadı ya da başkası koştu: $(cat "$gecici/kosan" 2> /dev/null)"; exit 1
    }
    [[ $(ekran 3) == *"program izle-sil"* && $(ekran 4) == *"program sil Enter;"* ]] || {
        echo "listede olmayan komut istemde beklemiyor"; exit 1
    }
    [[ $(ekran 5) != *kabuktan* && $(ekran 6) != *sunucu* && $(ekran 7) != *" sh"* ]] || {
        echo "bölmenin kendi komutu olmayan satır isteme yazıldı: $(ekran 5) $(ekran 6) $(ekran 7)"; exit 1
    }
    # kill-server hemen döner: kapanmakta olan sunucuya açılan oturum onunla birlikte ölür
    sunucu_kapat() {
        tmux kill-server 2> /dev/null
        for _ in {1..50}; do
            tmux list-sessions &> /dev/null || break
            sleep 0.1
        done
        sleep 0.2
    }
    # Biten son komut kayda girer: zsh kancası bölmeye, kayıt kancası dosyaya yazar, kurulunca listedeki yeniden koşar
    if command -v zsh > /dev/null; then
        sunucu_kapat
        rm -f "$gecici/kosan"
        printf 'PATH="%s/bin:$PATH"\nsource "%s/oturum.zsh"\n' "$gecici" "$(cd .. && pwd)" > "$gecici/.zshrc"
        son=$kayit/tmux_resurrect_20261125T090000.txt
        (
            export HOME=$gecici ZDOTDIR=$gecici XDG_DATA_HOME='' XDG_CONFIG_HOME='' SHELL
            SHELL=$(command -v zsh)
            tmux new-session -d -s son -x 200 -y 50 || exit 1
            for _ in 1 2 3 4; do tmux split-window -d -t =son: && tmux select-layout -t =son: tiled > /dev/null; done
            # Kullanıcının kendi kancası korunur, eklenti iki kez yüklenince iç içe geçmez
            tmux set-option -g @resurrect-hook-post-save-layout "touch '$gecici/kendi-kancasi'; :"
            ../oturum.tmux && ../oturum.tmux
            sleep 1
            while IFS= read -r bolme <&3 && IFS= read -r komut; do
                tmux send-keys -t "$bolme" -l -- "${komut/%;/\\;}"
                tmux send-keys -t "$bolme" Enter
            done 3< <(tmux list-panes -t =son: -F '#{pane_id}') <<- 'KOMUT'
			program izle uc
			program izle dort
			program sil bes
			program izle alti; program sil
			 program izle gizli
			KOMUT
            for _ in {1..50}; do
                [[ $(wc -l 2> /dev/null < "$gecici/kosan") == 6 ]] && break
                sleep 0.1
            done
            sleep 0.3
            tmux list-panes -s -t =son -F $'pane\t#{session_name}\t#{window_index}\t1\t:*\t#{pane_index}\t\t:/tmp\t#{pane_active}\t#{pane_current_command}\t:' > "$son"
            tmux list-windows -t =son -F $'window\t#{session_name}\t#{window_index}\t:p\t1\t:*\t#{window_layout}\t:' >> "$son"
            eval "$(tmux show-option -gqv @resurrect-hook-post-save-layout) $(printf %q "$son")"
            sunucu_kapat
            rm -f "$gecici/kosan"
            calistir() {
                shift
                bash -c "$*"
            }
            . ../scripts/kayit.sh
            kur yerel son 2> /dev/null
        ) || {
            echo "son komut sınaması kurulamadı"; exit 1
        }
        for _ in {1..50}; do
            [[ $(sort "$gecici/kosan" 2> /dev/null) == $'izle dort\nizle uc' && $(tmux capture-pane -p -t =son:.2) == *"program sil bes"* ]] && break
            sleep 0.1
        done
        [[ $(sort "$gecici/kosan" 2> /dev/null) == $'izle dort\nizle uc' ]] || {
            echo "biten komutlar koşmadı ya da başkası koştu: $(cat "$gecici/kosan" 2> /dev/null)"
            cut -f6,10,11 "$son"; exit 1
        }
        [[ $(tmux capture-pane -p -t =son:.2) == *"program sil bes"* && -e $gecici/kendi-kancasi ]] || {
            echo "listede olmayan biten komut istemde değil ya da kullanıcının kancası koşmadı"; exit 1
        }
    fi
fi
echo tamam
