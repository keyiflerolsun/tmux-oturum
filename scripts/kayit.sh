# shellcheck shell=bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# tmux-resurrect kaydındaki oturumlar: listeler, önizler, kurar, unutur. scripts/oturum yükler; makine bağlantısı (calistir) ve
# renkler oradan gelir.

KAYIT_ORTAK='
kayit_dizini() {
    d=$(tmux show-option -gqv @resurrect-dir 2>/dev/null)
    if [ -n "$d" ]; then
        case $d in "~") d=$HOME ;; "~/"*) d="$HOME/${d#~/}" ;; esac
        d=$(printf "%s" "$d" | sed "s|\\\$HOME|$HOME|g; s|\\\$HOSTNAME|$(uname -n)|g")
    elif [ -d "$HOME/.tmux/resurrect" ]; then
        d="$HOME/.tmux/resurrect"
    else
        d="${XDG_DATA_HOME:-$HOME/.local/share}/tmux/resurrect"
    fi
    printf "%s\n" "$d"
}
kayit_dosyalari() {
    d=$(kayit_dizini)
    for f in "$d"/tmux_resurrect_*.txt; do
        [ -e "$f" ] && printf "%s\n" "$f"
    done | sort -r
}
'
KAYIT_LISTE="$KAYIT_ORTAK"'
kayit_dosyalari | awk '\''BEGIN {
    cmd = "tmux list-sessions -F \"#{session_name}\" 2>/dev/null"
    while ((cmd | getline s) > 0) acik[s]
    close(cmd)
    FS = "\t"
}
{
    f = $0
    while ((getline < f) > 0) {
        if (($1 == "window" || $1 == "pane") && !($2 in acik)) {
            if (!($2 in dosya)) dosya[$2] = f
            if (dosya[$2] == f && $1 == "window") n[$2]++
        }
    }
    close(f)
}
END {
    for (s in dosya) {
        z = dosya[s]; sub(/.*_/, "", z)
        printf "K\t%s%s\t%s\t%d\t%s.%s %s:%s\n", substr(z, 1, 8), substr(z, 10, 6), s, n[s],
            substr(z, 7, 2), substr(z, 5, 2), substr(z, 10, 2), substr(z, 12, 2)
    }
}'\''
'

# tmux-resurrect kayıtları: yerel ve uzak makinelerde aynı POSIX sh + awk betiğiyle okunur, kurulur ve unutulur.
# İlk satırda dosya adı, devamında içeriği (önizleme için) döndürür.
kayit_al() {
    local makine=$1 ad=$2 hedef_dosya=$3 dosya
    calistir "$makine" "sh -s -- $(printf '%q' "$ad")" <<< "$KAYIT_ORTAK"'
ad=$1
kayit_dosyalari | while IFS= read -r dosya; do
    if awk -F"\t" -v s="$ad" '\''$1 == "window" && $2 == s { f = 1; exit } END { exit !f }'\'' "$dosya"; then
        printf "%s\n" "${dosya##*/}"
        cat "$dosya"
        exit 0
    fi
done
exit 1
' | {
        IFS= read -r dosya || return 1
        cat > "$hedef_dosya"
        printf '%s\n' "$dosya"
    }
}

# Kabuğa dönmüş bölmenin satırına son komutunu yazar: resurrect yalnız o an koşanı görür, izlenen Docker yeniden başlayınca biten
# "docker logs -f" kayıttan düşerdi. Satır, komut hâlâ koşuyormuş gibi olur (program alanı komutun ilk sözcüğü). Kabuk işleci
# taşıyan satır yazılmaz: listedeki girdiyle başlayan "docker logs x; rm y" kendiliğinden koşardı
tamamla() {
    local dosya=$1 gecici
    gecici=$(mktemp "$dosya.XXXXXX") || return
    tmux list-panes -a -F $'#{session_name}\t#{window_index}\t#{pane_index}\t#{@oturum-son-komut}' \
        | awk 'BEGIN { FS = OFS = "\t" }
            NR == FNR { son[$1, $2, $3] = $4; next }
            $1 == "pane" && $10 ~ /^(sh|bash|zsh|fish|dash|ksh)$/ && (k = son[$2, $3, $6]) != "" && k !~ /[;&|<>`$()]/ {
                program = k; sub(/ .*/, "", program); sub(/.*\//, "", program)
                $10 = program; $11 = ":" k
            }
            { print }' - "$dosya" > "$gecici" && cat "$gecici" > "$dosya"
    rm -f "$gecici"
}

# Oturumu en yeni kaydından kurar: pencereler, adları, bölmeler, dizinleri ve düzen. Bölmelerin içeriği gelmez;
# son komut @resurrect-processes'taki bir girdiyle eşleşirse yeniden başlar, eşleşmezse isteme yazılır ve Enter'ı bekler
# (kayıtta paket kaldıran ya da disk büyüten komut da olabilir). Satırlar resurrect'in save.sh biçiminde: alanların başındaki
# ":" boş alanı sekmeye karşı korur.
kur() {
    local makine=$1 ad=$2
    calistir "$makine" "sh -s -- $(printf '%q' "$ad")" <<< "$KAYIT_ORTAK"'
ad=$1
tmux has-session -t "=$ad" 2>/dev/null && exit 0
# Girdi biçimi resurrect ile aynı: tırnaklı girdi çok sözcüklü olabilir ("docker logs"), komutun başıyla sözcük sınırında eşleşir;
# ~ ile başlayan girdi komutun içinde aranır, :all: her komutu başlatır
listede() {
    komut=$1
    [ "$2" = ":all:" ] && return 0
    set -f
    eval "set -- $2"
    set +f
    for girdi do
        case $girdi in
            "~"?*) case $komut in *"${girdi#?}"*) return 0 ;; esac ;;
            ?*) case $komut in "$girdi" | "$girdi "*) return 0 ;; esac ;;
        esac
    done
    return 1
}
# Bölmede çalışan programın kendi komutu mu: kabuk beklerken kayda kabuğun kısa ömürlü alt süreci, başka programda onun alt süreci
# düşebilir. Çıplak kabuk da yazılmaz
kendi_komutu() {
    ilk=${1%% *}
    [ "${ilk##*/}" = "$2" ] || return 1
    case $1 in sh | bash | zsh | fish | dash | ksh) return 1 ;; esac
}
dosya=$(kayit_dosyalari | while IFS= read -r d; do
    awk -F"\t" -v s="$ad" '\''$1 == "window" && $2 == s { f = 1; exit } END { exit !f }'\'' "$d" && { printf "%s\n" "$d"; break; }
done)
[ -n "$dosya" ] || exit 1
sep=$(printf "\037")
tmp=$(mktemp)
trap "rm -f \"$tmp\"" EXIT
tr "\t" "$sep" <"$dosya" >"$tmp"
etkin_bolmeler=""
etkin_pencere=""
# Ayırıcı \037: sekme IFS'\''te boşluk sayılır, art arda sekmeler birleşip boş alan (başlıksız bölme) kayar
while IFS="$sep" read -r tur s pno etkin bayrak bno baslik dizin betkin program komut; do
    [ "$tur" = pane ] && [ "$s" = "$ad" ] || continue
    dizin=${dizin#:}; [ -d "$dizin" ] || dizin=$HOME
    if ! tmux has-session -t "=$ad" 2>/dev/null; then
        bolme=$(tmux new-session -d -P -F "#{pane_id}" -s "$ad" -c "$dizin")
        tmux move-window -s "=$ad:" -t "=$ad:$pno" 2>/dev/null
    elif ! tmux list-windows -t "=$ad" -F "#{window_index}" | grep -qx "$pno"; then
        bolme=$(tmux new-window -d -P -F "#{pane_id}" -t "=$ad:$pno" -c "$dizin")
    else
        # Son kurulan bölme bölünür: etkin (ilk) bölme bölününce yenisi hep onun ardına girer, sıra ters döner. Eşit dağıtım
        # sonrakine yer açar, asıl düzen aşağıda yazılır
        bolme=$(tmux split-window -d -P -F "#{pane_id}" -t "$bolme" -c "$dizin")
        tmux select-layout -t "$bolme" tiled
    fi
    # Bölme no değil kimlik: pane-base-index kayıttan sonra değiştiyse no kayar
    [ -n "$baslik" ] && tmux select-pane -t "$bolme" -T "$baslik"
    # Seçenek bölme kurulduktan sonra okunur: açılıştan sonra sunucu yoktur, ilk oturumla birlikte başlar ve ayarı o an yükler
    programlar=$(tmux show-option -gqv @resurrect-processes)
    [ "$betkin" = 1 ] && etkin_bolmeler="$etkin_bolmeler $bolme"
    komut=${komut#:}
    [ -n "$komut" ] || continue
    if listede "$komut" "$programlar"; then enter=1; elif kendi_komutu "$komut" "$program"; then enter=""; else continue; fi
    # -l: tuş adına benzeyen komut (Enter, C-c) metin kalır. Sondaki ";" tmux için komut ayırıcısıdır, kaçırılır
    case $komut in *";") komut="${komut%?}\;" ;; esac
    # Kurulur kurulmaz alınan kayıt, kabuğu henüz açılan bölmenin komutunu da taşır
    tmux set-option -p -t "$bolme" @oturum-son-komut "$komut"
    tmux send-keys -t "$bolme" -l -- "$komut"
    [ -n "$enter" ] && tmux send-keys -t "$bolme" Enter
done <"$tmp"
while IFS="$sep" read -r tur s pno pad etkin bayrak yerlesim otomatik; do
    [ "$tur" = window ] && [ "$s" = "$ad" ] || continue
    tmux rename-window -t "=$ad:$pno" "${pad#:}"
    [ "$otomatik" = on ] && tmux set-window-option -t "=$ad:$pno" automatic-rename on
    tmux select-layout -t "=$ad:$pno" "$yerlesim" 2>/dev/null
    [ "$etkin" = 1 ] && etkin_pencere="=$ad:$pno"
done <"$tmp"
for bno in $etkin_bolmeler; do tmux select-pane -t "$bno"; done
[ -n "$etkin_pencere" ] && tmux select-window -t "$etkin_pencere"
exit 0
'
}

# Kayıtlı oturumun pencereleri; çok bölmeli pencerenin düzeni kutularla, önizlemenin genişliğine ölçekli. Düzen tmux 3.8'in JSON
# biçiminde ({"t":"p","w":..} yaprakları) ya da eski "sağlama,GxY,x,y{...}" dizgisinde; yapraklar bölme sırasıyla gelir.
kayit_onizle() {
    awk -F'\t' -v s="$2" -v gen="$(($3 - 4 > 70 ? 70 : $3 - 4))" -v ev="$HOME" -v pembe="$PEMBE" -v yesil="$YESIL" \
        -v sol="$SOLUK" -v r="$R" '
    function kisa(d) { if (index(d, ev) == 1) d = "~" substr(d, length(ev) + 1); return d }
    function son(d,   n, parca) { sub(/\/$/, "", d); n = split(d, parca, "/"); return n ? parca[n] : d }
    function yuvarla(v) { return int(v + 0.5) }
    # Kenar bitleri üst 1, alt 2, sol 4, sağ 8; hücrenin karakteri bitlerin toplamından (kesişimler ├ ┬ ┼ kendiliğinden)
    function cizgi(y, x, bit) { if (!((y, x, bit) in kenar)) { kenar[y, x, bit]; izgara[y, x] += bit } }
    function kutu(x0, y0, x1, y1,   x, y) {
        for (x = x0; x < x1; x++) { cizgi(y0, x, 8); cizgi(y0, x + 1, 4); cizgi(y1, x, 8); cizgi(y1, x + 1, 4) }
        for (y = y0; y < y1; y++) { cizgi(y, x0, 2); cizgi(y + 1, x0, 1); cizgi(y, x1, 2); cizgi(y + 1, x1, 1) }
    }
    # Harf sayısı ve kesme hem UTF-8 bilen awk (gawk) hem baytla çalışan awk (mawk) için doğru: bayt kipinde UTF-8 devam baytı
    # sayılmaz, kesme harfin ortasına düşmez. Bayt aralığı UTF-8 kipinde geçersiz düzenli ifade: yalnız bayt kipinde kullanılır.
    function uzunluk(t) { return utf ? length(t) : length(t) - gsub(devam, "", t) }
    function kes(t, en,   i, n) {
        if (utf) return substr(t, 1, en)
        for (i = 1; i <= length(t); i++) if (substr(t, i, 1) !~ devam && ++n > en) return substr(t, 1, i - 1)
        return t
    }
    # Etiket ilk hücresine bütün yazılır, kapladığı öteki hücreler atlanır
    function yaz(y, x, metin, renk, en,   k, n) {
        metin = kes(metin, en); n = uzunluk(metin)
        if (!n) return
        harf[y, x] = metin; boya[y, x] = renk
        for (k = 1; k < n; k++) ortu[y, x + k]
    }
    function ciz(pno, yer,   tg, ty, n, t, a, i, G, Y, x0, y0, x1, y1, y, x, satir, onceki, h, rk) {
        delete izgara; delete kenar; delete harf; delete boya; delete ortu; n = 0
        if (substr(yer, 1, 1) == "{") {
            t = yer; match(t, /"w":[0-9]+,"h":[0-9]+/); t = substr(t, RSTART, RLENGTH); gsub(/[^0-9,]/, "", t); split(t, a, ","); tg = a[1]; ty = a[2]
            while (match(yer, /"t":"p","w":[0-9]+,"h":[0-9]+,"x":[0-9]+,"y":[0-9]+/)) {
                t = substr(yer, RSTART, RLENGTH); yer = substr(yer, RSTART + RLENGTH); gsub(/[^0-9,]/, "", t); split(t, a, ",")
                n++; w_[n] = a[2]; h_[n] = a[3]; x_[n] = a[4]; y_[n] = a[5]
            }
        } else {
            sub(/^[0-9a-f]+,/, "", yer); match(yer, /[0-9]+x[0-9]+/); t = substr(yer, RSTART, RLENGTH); split(t, a, "x"); tg = a[1]; ty = a[2]
            while (match(yer, /[0-9]+x[0-9]+,[0-9]+,[0-9]+,[0-9]+/)) {
                t = substr(yer, RSTART, RLENGTH); yer = substr(yer, RSTART + RLENGTH); gsub(/x/, ",", t); split(t, a, ",")
                n++; w_[n] = a[1]; h_[n] = a[2]; x_[n] = a[3]; y_[n] = a[4]
            }
        }
        if (n < 2 || !tg || !ty) return
        # Karakter iki kat uzun: yükseklik genişliğin yarısı oranında, 6-14 satır
        G = gen - 1; Y = yuvarla(G * ty / tg / 2); if (Y < 6) Y = 6; if (Y > 14) Y = 14
        for (i = 1; i <= n; i++) {
            # Kenar tmux ayırıcısının üstünde: sol/üst kenar x-1 (pencere kenarında 0), sağ/alt x+w; komşu kutular kenarı paylaşır
            x0 = yuvarla((x_[i] ? x_[i] - 1 : 0) * G / tg); x1 = yuvarla((x_[i] + w_[i]) * G / tg)
            y0 = yuvarla((y_[i] ? y_[i] - 1 : 0) * Y / ty); y1 = yuvarla((y_[i] + h_[i]) * Y / ty)
            kutu(x0, y0, x1, y1)
            if (y1 - y0 > 1) yaz(y0 + 1, x0 + 1, (i - 1 + taban[pno]) " " son(dizin[pno, i]), etkin[pno, i] ? yesil : pembe, x1 - x0 - 1)
            # Komut kutunun sağ alt köşesinde; kutu darsa sonu kesilip sağa yaslanır
            if (y1 - y0 > 2) { t = kes(komut[pno, i], x1 - x0 - 1); yaz(y1 - 1, x1 - uzunluk(t), t, sol, x1 - x0 - 1) }
        }
        for (y = 0; y <= Y; y++) {
            satir = "    "; onceki = ""
            for (x = 0; x <= G; x++) {
                if ((y, x) in ortu) continue
                if ((y, x) in harf) { h = harf[y, x]; rk = boya[y, x] }
                else { h = sekil[izgara[y, x] + 0]; rk = sol }
                if (rk != onceki) { satir = satir r rk; onceki = rk }
                satir = satir h
            }
            print satir r
        }
    }
    BEGIN {
        split(" ,│,│,│,─,┘,┐,┤,─,└,┌,├,─,┴,┬,┼", sk, ",")
        for (i = 0; i < 16; i++) sekil[i] = sk[i + 1]
        utf = length("ş") == 1; devam = "[\200-\277]"
    }
    $1 == "pane" && $2 == s {
        if (!($3 in bolme)) taban[$3] = $6
        bolme[$3]++; dizin[$3, bolme[$3]] = substr($8, 2); komut[$3, bolme[$3]] = $10; etkin[$3, bolme[$3]] = ($9 == 1)
    }
    $1 == "window" && $2 == s { sira[++np] = $3; ad[$3] = substr($4, 2); yerlesim[$3] = $7; aktif[$3] = ($5 == 1) }
    END {
        for (i = 1; i <= np; i++) { p = sira[i]
            printf "\n  %s%2s%s %s%s%s  %s%d bölme  %s%s\n", pembe, p, r, aktif[p] ? yesil : "", ad[p], r, sol, bolme[p], kisa(dizin[p, 1]), r
            if (bolme[p] > 1) ciz(p, yerlesim[p])
        }
    }' "$1"
}

# Kaydı unutur: oturumun satırları bütün kayıt dosyalarından silinir, dosyanın günü korunur (resurrect eskileri güne göre siler)
unut() {
    local makine=$1 ad=$2
    calistir "$makine" "sh -s -- $(printf '%q' "$ad")" <<< "$KAYIT_ORTAK"'
ad=$1
kayit_dosyalari | while IFS= read -r dosya; do
    awk -F"\t" -v s="$ad" '\''($1 == "window" || $1 == "pane" || $1 == "grouped_session") && $2 == s { f = 1; exit } END { exit !f }'\'' "$dosya" || continue
    gecici=$(mktemp "$dosya.XXXXXX")
    awk -F"\t" -v s="$ad" '\''!(($1 == "window" || $1 == "pane" || $1 == "grouped_session") && $2 == s)'\'' "$dosya" >"$gecici" \
        && touch -r "$dosya" "$gecici" && { chmod --reference="$dosya" "$gecici" 2>/dev/null || true; } && mv -f "$gecici" "$dosya" || rm -f "$gecici"
done
'
}
