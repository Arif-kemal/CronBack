ayarlari_oku() {
    local satir
    if ! IFS= read -r satir < "$proje_dizini/ayarlar.conf" ||
       [[ ! "$satir" =~ ^yedek_sayisi=([1-9][0-9]{0,3})$ ]]; then
        log_yaz "Ayarlar" hata "ayarlar.conf içinde yedek_sayisi 1 ile 9999 arasında olmalı."
        return 1
    fi
    yedek_sayisi=${BASH_REMATCH[1]}
}

eski_yedekleri_sil() {
    local kaynak="$1" yeni="$2" arsiv kayit i
    local -a yedekler=()

    # Sadece bu kaynak için otomatik oluşturulan yedekleri say.
    if [[ -L .cronback-kayit ]] || ! mkdir -p .cronback-kayit ||
       ! (set -C; printf '%s\n' "$kaynak" > ".cronback-kayit/$yeni"); then
        log_yaz "Temizlik" hata "Yedek alındı ama kaydı tutulamadı. Eski yedekler korunuyor."
        return 1
    fi
    for arsiv in "${kaynak##*/}"-????-??-??_??????.tar.gz; do
        kayit=".cronback-kayit/$arsiv"
        [[ -f "$kayit" && ! -L "$kayit" && "$(< "$kayit")" == "$kaynak" ]] || continue
        [[ -f "$arsiv" && ! -L "$arsiv" && -f "$arsiv.sha256" && ! -L "$arsiv.sha256" ]] || continue
        [[ "$arsiv" -nt "$kayit" || "$arsiv.sha256" -nt "$kayit" ]] && continue
        [[ "$arsiv" != "$yeni" ]] && yedekler+=("$arsiv")
    done

    # Tarihli adlar eskiden yeniye sıralanır. Yeni yedeğe bir yer ayır.
    for ((i=0; i<=${#yedekler[@]}-yedek_sayisi; i++)); do
        arsiv=${yedekler[i]}
        if ! rm -- "$arsiv" "$arsiv.sha256" ".cronback-kayit/$arsiv"; then
            log_yaz "Temizlik" hata "Eski yedek silinemedi: $arsiv"
            return 1
        fi
        log_yaz "Temizlik" basarili "Eski yedek silindi: $arsiv"
    done
}

yedekle() (
    local kaynak kaynak_adi hedef tarih hedef_dizin ozet_dosyasi
    local gecici gecici_arsiv gecici_ozet sonuc ozet

    if [[ $# -lt 1 || $# -gt 2 || ! -d "${1:-}" ]]; then
        log_yaz "Yedekleme" hata "Kullanım: bash cronback.sh --yedek-al <mevcut-klasör> [arşiv.tar.gz]"
        return 1
    fi
    if ! kaynak=$(realpath -e -- "$1"); then
        log_yaz "Yedekleme" hata "Kaynak klasör açılamadı: $1"
        return 1
    fi
    if [[ ! -r "$kaynak" || ! -x "$kaynak" ]]; then
        log_yaz "Yedekleme" hata "Kaynak klasörü okuma izni yok: $kaynak"
        return 1
    fi
    kaynak_adi=$(basename -- "$kaynak")
    hedef="${2:-}"
    if [[ -z "$hedef" ]]; then
        ayarlari_oku || return 1
        if ! tarih=$(date +%Y-%m-%d_%H%M%S); then
            log_yaz "Yedekleme" hata "Yedek adı için tarih alınamadı."
            return 1
        fi
        hedef="$kaynak_adi-$tarih.tar.gz"
    fi
    if ! hedef_dizin=$(realpath -e -- "$(dirname -- "$hedef")"); then
        log_yaz "Yedekleme" hata "Hedef klasör açılamadı: $hedef"
        return 1
    fi
    if [[ ! -w "$hedef_dizin" || ! -x "$hedef_dizin" ]]; then
        log_yaz "Yedekleme" hata "Hedef klasöre yazma izni yok: $hedef_dizin"
        return 1
    fi
    if [[ "$hedef_dizin" == "$kaynak" || "$hedef_dizin" == "${kaynak%/}/"* ]]; then
        log_yaz "Yedekleme" hata "Yedeği kaynak klasörün dışında bir yere kaydet."
        return 1
    fi
    if [[ -e "$hedef" || -L "$hedef" ]]; then
        log_yaz "Yedekleme" hata "Bu hedef zaten var: $hedef"
        return 1
    fi
    if [[ "$hedef_dizin" -ef . && "$(basename -- "$hedef")" == cronback.log ]]; then
        log_yaz "Yedekleme" hata "Bu hedef günlük dosyası için ayrılmış: $hedef"
        return 1
    fi
    ozet_dosyasi="$hedef.sha256"
    if [[ -e "$ozet_dosyasi" || -L "$ozet_dosyasi" ]]; then
        log_yaz "Yedekleme" hata "Bu hedef zaten var: $ozet_dosyasi"
        return 1
    fi
    if ! gecici=$(mktemp -d -- "$hedef_dizin/.cronback.XXXXXX"); then
        log_yaz "Yedekleme" hata "Geçici dizin oluşturulamadı: $hedef_dizin"
        return 1
    fi
    trap 'rm -rf -- "$gecici"' EXIT
    gecici_arsiv="$gecici/arsiv.tar.gz"
    gecici_ozet="$gecici/arsiv.tar.gz.sha256"
    umask 077
    if ! tar -czf "$gecici_arsiv" -C "$(dirname -- "$kaynak")" -- "$kaynak_adi"; then
        log_yaz "Yedekleme" hata "Arşiv oluşturulamadı: $hedef"
        return 1
    fi
    if ! sonuc=$(sha256sum < "$gecici_arsiv"); then
        log_yaz "Yedekleme" hata "SHA-256 özeti hesaplanamadı: $hedef"
        return 1
    fi
    ozet="${sonuc%% *}"
    if ! printf '%s\n' "$ozet" > "$gecici_ozet"; then
        log_yaz "Yedekleme" hata "SHA-256 özeti yazılamadı: $ozet_dosyasi"
        return 1
    fi

    # Önce özet dosyasını kaydet.
    if ! mv -nT -- "$gecici_ozet" "$ozet_dosyasi" || [[ -e "$gecici_ozet" ]]; then
        log_yaz "Yedekleme" hata "SHA-256 özeti kaydedilemedi: $ozet_dosyasi"
        return 1
    fi
    if ! mv -nT -- "$gecici_arsiv" "$hedef" || [[ -e "$gecici_arsiv" ]]; then
        rm -f -- "$ozet_dosyasi"
        log_yaz "Yedekleme" hata "Yedek hedefe kaydedilemedi: $hedef"
        return 1
    fi
    echo "Yedek oluşturuldu: $hedef"
    log_yaz "Yedekleme" basarili "Yedek oluşturuldu: $hedef"
    if [[ -z "${2:-}" ]]; then
        eski_yedekleri_sil "$kaynak" "$hedef"
    fi
)

icerik_goster() {
    local arsiv="${1:-}"

    if [[ $# -ne 1 || -z "$arsiv" ]]; then
        log_yaz "İçerik listeleme" hata "Kullanım: bash cronback.sh --icerik <arşiv.tar.gz>"
        return 1
    fi
    if [[ ! -f "$arsiv" || ! -r "$arsiv" ]] || ! tar -tzf - < "$arsiv"; then
        log_yaz "İçerik listeleme" hata "Arşiv içeriği listelenemedi: $arsiv"
        return 1
    fi
    log_yaz "İçerik listeleme" basarili "Arşiv içeriği listelendi: $arsiv"
}

yedek_dogru_mu() {
    local arsiv="${1:-}" ozet_dosyasi kayitli_ozet sonuc ozet

    if [[ $# -ne 1 || -z "$arsiv" ]]; then
        log_yaz "SHA-256 doğrulaması" hata "Kullanım: bash cronback.sh --dogrula <arşiv.tar.gz>"
        return 1
    fi
    if [[ ! -f "$arsiv" || ! -r "$arsiv" ]]; then
        log_yaz "SHA-256 doğrulaması" hata "Arşiv bulunamadı veya okunamadı: $arsiv"
        return 1
    fi
    ozet_dosyasi="$arsiv.sha256"
    if [[ ! -e "$ozet_dosyasi" ]]; then
        log_yaz "SHA-256 doğrulaması" hata "Kayıtlı SHA-256 özeti yok: $arsiv"
        return 1
    fi
    if [[ ! -f "$ozet_dosyasi" || "$(wc -c 2>/dev/null < "$ozet_dosyasi")" != 65 ]] ||
       ! IFS= read -r kayitli_ozet 2>/dev/null < "$ozet_dosyasi" ||
       [[ ! "$kayitli_ozet" =~ ^[0-9a-fA-F]{64}$ ]]; then
        log_yaz "SHA-256 doğrulaması" hata "SHA-256 özet dosyası geçersiz: $ozet_dosyasi"
        return 1
    fi
    if ! sonuc=$(sha256sum < "$arsiv"); then
        log_yaz "SHA-256 doğrulaması" hata "SHA-256 özeti hesaplanamadı: $arsiv"
        return 1
    fi
    ozet="${sonuc%% *}"
    if [[ "${kayitli_ozet,,}" != "$ozet" ]]; then
        log_yaz "SHA-256 doğrulaması" hata "SHA-256 eşleşmedi: $arsiv"
        return 1
    fi
    echo "SHA-256 eşleşti: $arsiv"
    log_yaz "SHA-256 doğrulaması" basarili "SHA-256 doğrulaması başarılı: $arsiv"
}

geri_yukle() (
    local arsiv="${1:-}" hedef="${2:-}" hedef_dizin hedef_adi gecici

    if [[ $# -ne 2 || -z "$arsiv" || -z "$hedef" ]]; then
        log_yaz "Geri yükleme" hata "Kullanım: bash cronback.sh --geri-yukle <arşiv.tar.gz> <hedef-klasör>"
        return 1
    fi
    if [[ ! -f "$arsiv" || ! -r "$arsiv" ]]; then
        log_yaz "Geri yükleme" hata "Arşiv bulunamadı veya okunamadı: $arsiv"
        return 1
    fi
    hedef_dizin=$(dirname -- "$hedef")
    if [[ ! -d "$hedef_dizin" || ! -w "$hedef_dizin" || ! -x "$hedef_dizin" ]]; then
        log_yaz "Geri yükleme" hata "Hedef dizin yok veya yazma izni bulunmuyor: $hedef_dizin"
        return 1
    fi
    hedef_adi=$(basename -- "$hedef")
    hedef="$hedef_dizin/$hedef_adi"
    if [[ -e "$hedef" || -L "$hedef" ]]; then
        log_yaz "Geri yükleme" hata "Bu hedef zaten var: $2"
        return 1
    fi
    if [[ "$hedef_dizin" -ef . && "$hedef_adi" == cronback.log ]]; then
        log_yaz "Geri yükleme" hata "Bu hedef günlük dosyası için ayrılmış: $2"
        return 1
    fi
    if ! gecici=$(mktemp -d -- "$hedef_dizin/.cronback.XXXXXX"); then
        log_yaz "Geri yükleme" hata "Geçici dizin oluşturulamadı: $hedef_dizin"
        return 1
    fi
    trap 'rm -rf -- "$gecici"' EXIT
    if ! tar -xzf - -C "$gecici" < "$arsiv"; then
        log_yaz "Geri yükleme" hata "Arşiv geri yüklenemedi: $arsiv"
        return 1
    fi
    if ! mv -nT -- "$gecici" "$hedef" || [[ -d "$gecici" ]]; then
        log_yaz "Geri yükleme" hata "Yedek hedefe geri yüklenemedi: $2"
        return 1
    fi
    echo "Yedek geri yüklendi: $2"
    log_yaz "Geri yükleme" basarili "Yedek geri yüklendi: $2"
)
