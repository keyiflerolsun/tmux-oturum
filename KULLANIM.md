# tmux-oturum kullanımı

Kurulum ve genel bakış [README](README.md)'de.

## Kullanım

tmux'ta `prefix g`, zsh'ta `ctrl-g`. Listede olmayan bir ad yazıp enter'a basmak o adla yeni oturum açar. Makine adıyla
aramak o makinenin bütün satırlarını bırakır; bulanık arama için sorgunun başına `'`.

| Tuş | İş |
|---|---|
| `enter` | Oturuma ya da pencereye geç; `+ yeni oturum` satırında o makinede yeni oturum; `↺ kayıtlı` satırında oturumu kur ve geç |
| `ctrl-x` | Oturumu kaydedip kapat; pencere satırında yalnız pencereyi; `↺ kayıtlı` satırında kaydı unut. Üçü de `e` yazıp onaylamadan yapılmaz |
| `ctrl-r` | Oturumun ya da pencerenin adını değiştir |
| `ctrl-f` | Satırın makinesinde dizin seç (ev dizini, zoxide geçmişi, `/opt`, `/srv`, …) ve orada yeni oturum aç |
| `ctrl-b` | Dizinlerden oturum listesine dön |
| `ctrl-t` | Listeyi yeniden yükle; yanıt vermeyen makineleri yeniden dener |
| `?` | Önizlemeyi aç, kapat |

Aynı adla oturum varsa yenisi açılmaz, ona geçilir. Bir oturumdaki son kabuğu kapatınca (`ctrl-d`) tmux'tan düşmezsin, önceki
oturuma geçersin. Kayıtlı oturum pencereleri, bölmeleri, dizinleri ve düzeniyle kurulur. Bölmenin son
komutu tmux-resurrect'in `@resurrect-processes` seçeneğindeki bir girdiyle başlıyorsa yeniden koşar; değilse isteme yazılır, koşması
için Enter'a basarsın. zsh'ta (`oturum.zsh` yüklüyse) bitmiş son komut da kayda girer; boşlukla başlayan ya da `;`, `|`, `&`, `$`
gibi kabuk işareti taşıyan komut girmez. Çok sözcüklü girdi tırnakla yazılır:

```tmux
set -g @resurrect-processes 'ssh "docker logs" "tail -f"'
```

## Ayarlar

| Seçenek | Varsayılan | Ne yapar |
|---|---|---|
| `@oturum-tus` | `g` | prefix'ten sonra listeyi açan tuş |
| `@oturum-genislik` | `90%` | açılır pencerenin genişliği |
| `@oturum-yukseklik` | `75%` | açılır pencerenin yüksekliği |
| `@oturum-onizleme` | (boş) | önizlemenin yeri ve boyu, fzf yazımıyla; boşsa sağda %65 |
| `@oturum-makineler` | (boş) | Tailscale dışındaki makineler: `~/.ssh/config`'teki adları, boşlukla ayrılmış |
| `@oturum-onceye-don` | `on` | oturum kapanınca önceki oturuma geç |
| `@oturum-fzf` | (boş) | fzf'e eklenecek seçenekler (renk vb.) |
| `@oturum-sure` | `2` | makine başına bekleme üst sınırı (sn); aşan makine yanıt vermeyenlere düşer |

```tmux
set -g @oturum-tus 'f'                    # prefix f
set -g @oturum-onizleme 'down,50%'        # önizleme altta
set -g @oturum-makineler 'nas pi'         # ~/.ssh/config'teki Host adları
set -g @oturum-fzf "--color=bg+:#343746,pointer:#ff79c6"
```

## Bağlantı

- Tailscale makineleri: açık, Linux ve Tailscale SSH'ı olanlar `tailscale status`tan, `root` kullanıcısıyla. Host anahtarları da
  oradan gelir; ilk bağlantıda onay sorulmaz.
- `@oturum-makineler`: ssh config'teki kullanıcı, port ve anahtarla. Host anahtarını bir kez elle ssh ile kabul etmiş olmalısın,
  yoksa makine listede görünmez.
- Tailscale SSH'ın onay (check) istediği makine sarı satırda görünür. Enter onay adresini verir; tarayıcıda onaylayınca liste
  yeniden açılır.
- Her makineye en çok `@oturum-sure` (2 sn) beklenir; yanıt vermeyen makineler başlıkta adlarıyla görünür, `ctrl-t` yeniden
  dener. Bağlantı 10 dk açık tutulur, sonraki açılış ve önizlemeler hızlıdır. Makine yeniden başlayıp bağlantı bayatlarsa
  ~10 sn'de kapanır, sonraki açılış yenisini kurar.

## Geliştirme

- `tests/sina.sh`: listeyi sahte makinelerle (`tests/sahte/`) kurup sırasını ve biçimini denetler.
- `tests/ekran.sh`: seçicinin ekran görüntüsünü kendi tmux görünümünle ve aynı sahte makinelerle geçici dizine çeker, yolunu basar;
  README'dekini yenilemek için `tests/ekran.sh .github/ekran.png`.
  Gerçek makine adın ve oturumların görünmez. Gerekenler: `unshare`, `aha`, `chromium`.
