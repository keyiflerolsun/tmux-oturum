# tmux-oturum

Bütün makinelerindeki tmux oturumları tek listede: bu makine, [Tailscale](https://tailscale.com/) ağındaki sunucular ve ssh ile
eriştiğin öteki makineler. Birini seçip enter'a bas; oturum hangi makinede olursa olsun terminalin oraya geçer.

![tmux-oturum: solda makineler, oturumları ve pencereleri; sağda seçili uzak oturumun önizlemesi](.github/ekran.png)

- **Makine listesi kendiliğinden:** Tailscale'de açık olan Linux makineler her açılışta bulunur, elle liste tutulmaz.
- **Tek bakışta:** her makinenin oturumları, pencereleri ve hangisine bağlı olduğun; seçili oturumun ekranı yanda.
- **İç içe tmux yok:** uzak oturuma geçince terminal doğrudan uzak tmux'a bağlanır; `prefix d` ile kaldığın yere dönersin.
- **Yeni oturum her yerde:** makinenin `+ yeni oturum` satırı, ya da `ctrl-f` ile o makinede bir dizin seçip orada.
- **Kayıtlı oturumlar:** [tmux-resurrect](https://github.com/tmux-plugins/tmux-resurrect) kaydında olup açık olmayan oturumlar
  o makinenin altında `↺ kayıtlı` satırı; enter yalnız o oturumu kurar, bütün sunucuyu değil.
- **Beklemez:** makineler aynı anda sorulur, her birine en çok 2 sn; yanıt vermeyenler başlıkta sayılır, `ctrl-t` yeniden
  dener. `esc` hemen kapatır.

## Ne nerede

| Yer | Ne |
|---|---|
| `oturum.tmux` | TPM eklenti girişi: tuş bağı ve seçenekler |
| `oturum.zsh` | tmux dışından açma (`ctrl-g`) |
| `scripts/oturum` | Liste, önizleme, makine bağlantısı ve oturum işlemleri |
| `scripts/kayit.sh` | Kayıtlı oturumlar (tmux-resurrect): listeleme, önizleme, kurma, unutma |
| `tests/` | Sahte makinelerle sınama ve README ekran görüntüsü |
| [KULLANIM.md](KULLANIM.md) | Tuşlar, ayarlar, bağlantı ayrıntısı, geliştirme |

## Ne yapmak istiyorsan

| Amaç | Komut |
|---|---|
| Kur ([TPM](https://github.com/tmux-plugins/tpm)) | `~/.tmux.conf` (oh-my-tmux'ta `~/.tmux.conf.local`): `set -g @plugin 'keyiflerolsun/tmux-oturum'` |
| tmux dışından da aç | `~/.zshrc`: `source ~/.tmux/plugins/tmux-oturum/oturum.zsh` |
| Listeyi aç | tmux'ta `prefix g`, zsh'ta `ctrl-g` |
| Tuşu ya da makineleri değiştir | [KULLANIM.md](KULLANIM.md#ayarlar) |

Gerekenler: tmux ≥ 3.2 (oturum kapanınca öncekine dönüş için 3.4), fzf, bash. Tailscale makineleri için `tailscale` ve `jq`;
dizin önerileri için `zoxide`. Uzak makinede yalnız tmux.

## Kaynak

[omerxx/tmux-sessionx](https://github.com/omerxx/tmux-sessionx)'ten çatallanıp yeniden yazıldı. Lisans: GPL-3.0.
