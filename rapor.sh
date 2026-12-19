rapor_olustur() (
    local dizin="${1:-}" arsiv boyut tarih kalan_alan gecici baslik
    local adet=0 toplam=0
    local -a yedekler satirlar

    if [[ $# -ne 1 || -z "$dizin" ]]; then
        log_yaz "Rapor" hata "Kullanım: bash cronback.sh --rapor <dizin>"
        return 1
    fi
    if [[ ! -d "$dizin" || ! -r "$dizin" || ! -x "$dizin" ]]; then
        log_yaz "Rapor" hata "Dizin bulunamadı veya açılamadı: $dizin"
        return 1
    fi
    if ! tarih=$(date '+%Y-%m-%d %H:%M:%S'); then
        log_yaz "Rapor" hata "Rapor için tarih alınamadı."
        return 1
    fi
    set -o pipefail
    if ! kalan_alan=$(df -h --output=avail -- "$dizin" | tail -n 1 | grep -oE '[^[:space:]]+$'); then
        log_yaz "Rapor" hata "Kalan disk alanı alınamadı: $dizin"
        return 1
    fi

    shopt -s nullglob dotglob
    yedekler=("$dizin"/*.tar.gz)
    satirlar=("Yedek raporu" "Tarih: $tarih" "Dizin: $dizin")
    for arsiv in "${yedekler[@]}"; do
        if [[ ! -f "$arsiv" || -L "$arsiv" ]]; then
            continue
        fi
        if ! boyut=$(stat -c %s -- "$arsiv"); then
            log_yaz "Rapor" hata "Dosya boyutu alınamadı: $arsiv"
            return 1
        fi
        satirlar+=("${arsiv##*/} - $boyut bayt")
        adet=$((adet + 1))
        toplam=$((toplam + boyut))
    done
    if [[ "$adet" -eq 0 ]]; then
        satirlar+=("Yedek bulunamadı.")
    fi
    satirlar+=("Toplam yedek: $adet" "Toplam boyut: $toplam bayt" "Kalan disk alanı: $kalan_alan")

    if [[ -L rapor.txt || ( -e rapor.txt && ! -f rapor.txt ) ]]; then
        log_yaz "Rapor" hata "Rapor dosyasına yazılamadı: rapor.txt"
        return 1
    fi
    if [[ -s rapor.txt ]]; then
        if ! IFS= read -r -n 13 baslik < rapor.txt || [[ "$baslik" != "Yedek raporu" ]]; then
            log_yaz "Rapor" hata "Mevcut dosya rapor biçiminde değil: rapor.txt"
            return 1
        fi
    fi
    if ! gecici=$(mktemp -- .rapor.XXXXXX); then
        log_yaz "Rapor" hata "Geçici rapor dosyası oluşturulamadı."
        return 1
    fi
    trap 'rm -f -- "$gecici"' EXIT
    if ! printf '%s\n' "${satirlar[@]}" > "$gecici" || ! mv -fT -- "$gecici" rapor.txt; then
        log_yaz "Rapor" hata "Rapor dosyasına yazılamadı: rapor.txt"
        return 1
    fi
    printf '%s\n' "${satirlar[@]}"
    log_yaz "Rapor" basarili "Rapor oluşturuldu: $dizin"
)

cron_ayarla() (
    local islem="$1" dizin gecici mesaj
    if [[ "$islem" == ekle ]]; then
        if [[ $# -ne 2 || ! -d "$2" || ! -r "$2" || ! -x "$2" || ! -w "$2" ]]; then
            log_yaz "Cron" hata "Rapor için okunabilir ve yazılabilir bir dizin seçin."
            return 1
        fi
        dizin=$(realpath -e -- "$2") || return 1
        if [[ "$dizin$proje_dizini" == *["'%"$'\n']* ]]; then
            log_yaz "Cron" hata "Cron yolunda tek tırnak, yüzde işareti veya satır sonu kullanmayın."
            return 1
        fi
    elif [[ $# -ne 1 ]]; then
        log_yaz "Cron" hata "Kullanım: bash cronback.sh --cron-kaldir"
        return 1
    fi

    gecici=$(mktemp -d) || return 1
    trap 'rm -rf -- "$gecici"' EXIT
    if ! LC_ALL=C crontab -l > "$gecici/eski" 2> "$gecici/hata"; then
        if ! grep -q '^no crontab for ' "$gecici/hata"; then
            log_yaz "Cron" hata "Görevler okunamadı. Crontab izinlerini kontrol edin."
            return 1
        fi
    fi
    # Diğer görevlere dokunmadan kendi satırımızı yenile.
    sed '/ # CronBack-rapor$/d' "$gecici/eski" > "$gecici/yeni" || return 1
    mesaj="Otomatik rapor görevi kaldırıldı."
    if [[ "$islem" == ekle ]]; then
        echo "0 9 * * * cd '$dizin' && /bin/bash '$proje_dizini/cronback.sh' --rapor . # CronBack-rapor" >> "$gecici/yeni" || return 1
        mesaj="Her gün 09.00 için rapor görevi eklendi: $dizin"
    fi
    if ! crontab "$gecici/yeni"; then
        log_yaz "Cron" hata "Görevler kaydedilemedi. Crontab izinlerini kontrol edin."
        return 1
    fi
    echo "$mesaj"
    log_yaz "Cron" basarili "$mesaj"
)
