ayarlari_oku() {
    local satir
    if ! IFS= read -r satir < "$proje_dizini/ayarlar.conf"; then
        log_yaz "ayarlar" hata "ayarlar.conf okunamadı"
        return 1
    fi
    if [[ ! "$satir" =~ ^yedek_sayisi=[1-9][0-9]{0,3}$ ]]; then
        log_yaz "ayarlar" hata "ayarlar.conf içinde yedek_sayisi 1 ile 9999 arasında olmalı"
        return 1
    fi
    yedek_sayisi=${satir#yedek_sayisi=}
}

eski_yedekleri_sil() (
    local kaynak="$1" yeni="$2" arsiv kayit silinecek i
    local yedekler=()

    kayit=".cronback-kayit/$yeni"
    if [[ -L .cronback-kayit ]] || ! mkdir -p .cronback-kayit; then
        log_yaz "temizlik" hata "yedek alındı ama kayıt klasörü açılamadı. eski yedekler duruyor"
        return 1
    fi
    # aynı isimde bir kayıt varsa üzerine yazmayalım
    set -o noclobber
    if [[ -e "$kayit" || -L "$kayit" ]] || ! printf '%s\n' "$kaynak" > "$kayit"; then
        log_yaz "temizlik" hata "yedek alındı ama kaydı tutulamadı. eski yedekler duruyor"
        return 1
    fi

    for arsiv in "${kaynak##*/}"-????-??-??_??????.tar.gz; do
        if [[ "$arsiv" == "$yeni" || ! -f "$arsiv" || -L "$arsiv" ]]; then
            continue
        fi
        kayit=".cronback-kayit/$arsiv"
        # farklı yerlerde aynı isimde klasörler olabilir
        if [[ ! -f "$kayit" || -L "$kayit" || "$(cat -- "$kayit")" != "$kaynak" ]]; then
            continue
        fi
        if [[ ! -f "$arsiv.sha256" || -L "$arsiv.sha256" ]]; then
            continue
        fi
        # kayıttan sonra değişen dosyalara dokunmayalım
        if [[ "$arsiv" -nt "$kayit" || "$arsiv.sha256" -nt "$kayit" ]]; then
            continue
        fi
        yedekler+=("$arsiv")
    done

    # yeni yedeği listeye almadık, onu da sayalım
    silinecek=$(( ${#yedekler[@]} + 1 - yedek_sayisi ))
    for ((i = 0; i < silinecek; i++)); do
        arsiv=${yedekler[i]}
        if ! rm -- "$arsiv" "$arsiv.sha256" ".cronback-kayit/$arsiv"; then
            log_yaz "temizlik" hata "eski yedek silinemedi: $arsiv"
            return 1
        fi
        log_yaz "temizlik" basarili "eski yedek silindi: $arsiv"
    done
)

ozet_hesapla() {
    local sonuc
    sonuc=$(sha256sum < "$1") || return 1
    # sha256sum çıktısının sadece ilk kısmı lazım
    echo "${sonuc%% *}"
}

yedekle() (
    local kaynak kaynak_adi hedef="$2" tarih hedef_klasor ozet_dosyasi yedek_sayisi
    local gecici gecici_arsiv gecici_ozet dosya

    if (( $# < 1 || $# > 2 )); then
        log_yaz "yedekleme" hata "kullanım: bash cronback.sh --yedek-al <klasör> [arşiv.tar.gz]"
        return 1
    fi
    if [[ ! -d "$1" ]]; then
        log_yaz "yedekleme" hata "yedeklemek için bir klasör seçin: $1"
        return 1
    fi
    if ! kaynak=$(realpath -e -- "$1") || [[ ! "$kaynak" -ef "$1" ]]; then
        log_yaz "yedekleme" hata "klasör açılamadı: $1"
        return 1
    fi
    if [[ ! -r "$kaynak" || ! -x "$kaynak" ]]; then
        log_yaz "yedekleme" hata "bu klasörü okuma izniniz yok: $kaynak"
        return 1
    fi
    kaynak_adi=$(basename -- "$kaynak")
    if [[ -z "$hedef" ]]; then
        ayarlari_oku || return 1
        if ! tarih=$(date +%Y-%m-%d_%H%M%S); then
            log_yaz "yedekleme" hata "yedek adı için tarih alınamadı"
            return 1
        fi
        hedef="$kaynak_adi-$tarih.tar.gz"
    fi

    if ! hedef_klasor=$(realpath -e -- "$(dirname -- "$hedef")"); then
        log_yaz "yedekleme" hata "yedeğin kaydedileceği klasör açılamadı: $hedef"
        return 1
    fi
    if [[ ! -w "$hedef_klasor" || ! -x "$hedef_klasor" ]]; then
        log_yaz "yedekleme" hata "bu klasöre yazma izniniz yok: $hedef_klasor"
        return 1
    fi
    if [[ "$hedef_klasor" == "$kaynak" || "$hedef_klasor" == "${kaynak%/}/"* ]]; then
        log_yaz "yedekleme" hata "yedeği bu klasörün dışına kaydedin: $kaynak"
        return 1
    fi
    if [[ "$hedef_klasor" -ef . && "$(basename -- "$hedef")" == cronback.log ]]; then
        log_yaz "yedekleme" hata "cronback.log günlük için ayrıldı, başka bir ad seçin"
        return 1
    fi
    ozet_dosyasi="$hedef.sha256"
    for dosya in "$hedef" "$ozet_dosyasi"; do
        if [[ -e "$dosya" || -L "$dosya" ]]; then
            log_yaz "yedekleme" hata "bu isim zaten kullanılıyor: $dosya"
            return 1
        fi
    done

    if ! gecici=$(mktemp -d -- "$hedef_klasor/.cronback.XXXXXX"); then
        log_yaz "yedekleme" hata "geçici klasör oluşturulamadı: $hedef_klasor"
        return 1
    fi
    # işlem yarıda kalırsa geçici dosyalar kalmasın
    trap 'rm -rf -- "$gecici"' EXIT
    gecici_arsiv="$gecici/arsiv.tar.gz"
    gecici_ozet="$gecici/arsiv.tar.gz.sha256"
    umask 077
    if ! tar -czf "$gecici_arsiv" -C "$(dirname -- "$kaynak")" -- "$kaynak_adi"; then
        log_yaz "yedekleme" hata "arşiv oluşturulamadı: $hedef"
        return 1
    fi
    if ! ozet_hesapla "$gecici_arsiv" > "$gecici_ozet"; then
        log_yaz "yedekleme" hata "SHA-256 özeti oluşturulamadı: $ozet_dosyasi"
        return 1
    fi

    # mv -n dosyanın üzerine yazmaz ama her zaman hata da vermez
    if ! mv -nT -- "$gecici_ozet" "$ozet_dosyasi" || [[ -e "$gecici_ozet" ]]; then
        log_yaz "yedekleme" hata "özet kaydedilemedi: $ozet_dosyasi"
        return 1
    fi
    if ! mv -nT -- "$gecici_arsiv" "$hedef" || [[ -e "$gecici_arsiv" ]]; then
        rm -f -- "$ozet_dosyasi"
        log_yaz "yedekleme" hata "yedek kaydedilemedi: $hedef"
        return 1
    fi
    echo "yedek alındı: $hedef"
    log_yaz "yedekleme" basarili "yedek alındı: $hedef"
    if [[ -z "$2" ]]; then
        eski_yedekleri_sil "$kaynak" "$hedef"
    fi
)

icerik_goster() {
    local arsiv="$1"

    if [[ $# -ne 1 || -z "$arsiv" ]]; then
        log_yaz "içerik" hata "kullanım: bash cronback.sh --icerik <arşiv.tar.gz>"
        return 1
    fi
    if [[ ! -f "$arsiv" || ! -r "$arsiv" ]] || ! tar -tzf - < "$arsiv"; then
        log_yaz "içerik" hata "arşivin içeriği gösterilemedi: $arsiv"
        return 1
    fi
    log_yaz "içerik" basarili "arşivin içeriği gösterildi: $arsiv"
}

yedek_dogru_mu() {
    local arsiv="$1" ozet_dosyasi kayitli_ozet ozet

    if [[ $# -ne 1 || -z "$arsiv" ]]; then
        log_yaz "kontrol" hata "kullanım: bash cronback.sh --dogrula <arşiv.tar.gz>"
        return 1
    fi
    if [[ ! -f "$arsiv" || ! -r "$arsiv" ]]; then
        log_yaz "kontrol" hata "arşiv okunamadı: $arsiv"
        return 1
    fi
    ozet_dosyasi="$arsiv.sha256"
    if [[ ! -f "$ozet_dosyasi" || ! -r "$ozet_dosyasi" ]]; then
        log_yaz "kontrol" hata "özet dosyası yok ya da okunamıyor: $ozet_dosyasi"
        return 1
    fi
    # 64 karakterlik özetin sonunda bir de satır sonu var
    if [[ "$(wc -c < "$ozet_dosyasi")" != 65 ]]; then
        log_yaz "kontrol" hata "özet dosyasının boyutu yanlış: $ozet_dosyasi"
        return 1
    fi
    if ! IFS= read -r kayitli_ozet < "$ozet_dosyasi" || [[ ! "$kayitli_ozet" =~ ^[0-9a-fA-F]{64}$ ]]; then
        log_yaz "kontrol" hata "geçersiz SHA-256 özeti: $ozet_dosyasi"
        return 1
    fi
    if ! ozet=$(ozet_hesapla "$arsiv"); then
        log_yaz "kontrol" hata "SHA-256 özeti hesaplanamadı: $arsiv"
        return 1
    fi
    if [[ "${kayitli_ozet,,}" != "$ozet" ]]; then
        log_yaz "kontrol" hata "yedek kayıtlı özetle uyuşmuyor: $arsiv"
        return 1
    fi
    echo "yedek doğru: $arsiv"
    log_yaz "kontrol" basarili "yedek doğru: $arsiv"
}

geri_yukle() (
    local arsiv="$1" hedef="$2" hedef_klasor hedef_adi gecici

    if [[ $# -ne 2 || -z "$arsiv" || -z "$hedef" ]]; then
        log_yaz "geri yükleme" hata "kullanım: bash cronback.sh --geri-yukle <arşiv.tar.gz> <yeni-klasör>"
        return 1
    fi
    if [[ ! -f "$arsiv" || ! -r "$arsiv" ]]; then
        log_yaz "geri yükleme" hata "arşiv okunamadı: $arsiv"
        return 1
    fi
    hedef_klasor=$(dirname -- "$hedef")
    if [[ ! -d "$hedef_klasor" || ! -w "$hedef_klasor" || ! -x "$hedef_klasor" ]]; then
        log_yaz "geri yükleme" hata "bu klasör yok ya da yazma izniniz yok: $hedef_klasor"
        return 1
    fi
    hedef_adi=$(basename -- "$hedef")
    hedef="$hedef_klasor/$hedef_adi"
    if [[ -e "$hedef" || -L "$hedef" ]]; then
        log_yaz "geri yükleme" hata "bu isim zaten kullanılıyor, yeni bir klasör adı yazın: $2"
        return 1
    fi
    if [[ "$hedef_klasor" -ef . && "$hedef_adi" == cronback.log ]]; then
        log_yaz "geri yükleme" hata "cronback.log günlük için ayrıldı, başka bir ad seçin"
        return 1
    fi

    if ! gecici=$(mktemp -d -- "$hedef_klasor/.cronback.XXXXXX"); then
        log_yaz "geri yükleme" hata "geçici klasör oluşturulamadı: $hedef_klasor"
        return 1
    fi
    trap 'rm -rf -- "$gecici"' EXIT
    if ! tar -xzf - -C "$gecici" < "$arsiv"; then
        log_yaz "geri yükleme" hata "arşiv açılamadı: $arsiv"
        return 1
    fi
    if ! mv -nT -- "$gecici" "$hedef" || [[ -d "$gecici" ]]; then
        log_yaz "geri yükleme" hata "yedek geri yüklenemedi: $2"
        return 1
    fi
    echo "yedek geri yüklendi: $2"
    log_yaz "geri yükleme" basarili "yedek geri yüklendi: $2"
)
