rapor_olustur() (
    local klasor="$1" arsiv boyut tarih kalan_alan gecici baslik
    local adet=0 toplam=0
    local yedekler satirlar

    if [[ $# -ne 1 || -z "$klasor" ]]; then
        log_yaz "rapor" hata "kullanım: bash cronback.sh --rapor <klasör>"
        return 1
    fi
    if [[ ! -d "$klasor" || ! -r "$klasor" || ! -x "$klasor" ]]; then
        log_yaz "rapor" hata "klasörü açamadım: $klasor"
        return 1
    fi
    if ! tarih=$(date '+%Y-%m-%d %H:%M:%S'); then
        log_yaz "rapor" hata "rapor için tarihi alamadım"
        return 1
    fi
    set -o pipefail
    if ! kalan_alan=$(df -h --output=avail -- "$klasor" | tail -n 1 | grep -oE '[^[:space:]]+$'); then
        log_yaz "rapor" hata "diskte ne kadar boş yer kaldığını göremiyorum: $klasor"
        return 1
    fi

    # gizli yedekleri de sayalım, hiç yedek yoksa liste boş kalsın
    shopt -s nullglob dotglob
    yedekler=("$klasor"/*.tar.gz)
    satirlar=("Yedek raporu" "tarih: $tarih" "klasör: $klasor")
    for arsiv in "${yedekler[@]}"; do
        if [[ ! -f "$arsiv" || -L "$arsiv" ]]; then
            continue
        fi
        if ! boyut=$(stat -c %s -- "$arsiv"); then
            log_yaz "rapor" hata "dosyanın boyutunu okuyamıyorum: $arsiv"
            return 1
        fi
        satirlar+=("${arsiv##*/} - $boyut bayt")
        adet=$((adet + 1))
        toplam=$((toplam + boyut))
    done
    if (( adet == 0 )); then
        satirlar+=("bu klasörde yedek yok")
    fi
    satirlar+=("yedek sayısı: $adet" "toplam boyut: $toplam bayt" "boş disk alanı: $kalan_alan")

    if [[ -L rapor.txt || ( -e rapor.txt && ! -f rapor.txt ) ]]; then
        log_yaz "rapor" hata "rapor.txt dosyasına yazamıyorum"
        return 1
    fi
    # rapor.txt başka bir dosyaysa üzerine yazmayalım
    if [[ -s rapor.txt ]]; then
        if ! IFS= read -r -n 13 baslik < rapor.txt || [[ "$baslik" != "Yedek raporu" ]]; then
            log_yaz "rapor" hata "rapor.txt içinde başka bir şey var, üzerine yazmadım"
            return 1
        fi
    fi
    if ! gecici=$(mktemp -- .rapor.XXXXXX); then
        log_yaz "rapor" hata "geçici rapor dosyasını oluşturamadım"
        return 1
    fi
    trap 'rm -f -- "$gecici"' EXIT
    if ! printf '%s\n' "${satirlar[@]}" > "$gecici" || ! mv -fT -- "$gecici" rapor.txt; then
        log_yaz "rapor" hata "rapor.txt dosyasına yazamıyorum"
        return 1
    fi
    printf '%s\n' "${satirlar[@]}"
    log_yaz "rapor" basarili "raporunu hazırladım: $klasor"
)

cron_ayarla() (
    local islem="$1" klasor="$2" gecici mesaj

    if [[ "$islem" == --cron-ekle ]]; then
        if (( $# != 2 )); then
            log_yaz "cron" hata "kullanım: bash cronback.sh --cron-ekle <klasör>"
            return 1
        fi
        if [[ ! -d "$klasor" || ! -r "$klasor" || ! -x "$klasor" || ! -w "$klasor" ]]; then
            log_yaz "cron" hata "okuma ve yazma iznin olan bir klasör seç: $klasor"
            return 1
        fi
        if ! klasor=$(realpath -e -- "$2") || [[ ! "$klasor" -ef "$2" ]]; then
            log_yaz "cron" hata "klasörün yolunu bulamadım: $2"
            return 1
        fi
        # bu karakterler cron satırını bozabilir
        case "$klasor$proje_dizini" in
            *"'"*|*%*|*$'\n'*)
                log_yaz "cron" hata "klasör yolunda tek tırnak, yüzde işareti veya satır sonu olmasın"
                return 1
                ;;
        esac
    elif (( $# != 1 )); then
        log_yaz "cron" hata "kullanım: bash cronback.sh --cron-kaldir"
        return 1
    fi

    gecici=$(mktemp -d) || return 1
    trap 'rm -rf -- "$gecici"' EXIT
    if ! LC_ALL=C crontab -l > "$gecici/eski" 2> "$gecici/hata"; then
        if ! grep -q '^no crontab for ' "$gecici/hata"; then
            log_yaz "cron" hata "cron görevlerini okuyamadım, izinlerini kontrol et"
            return 1
        fi
    fi

    if [[ "$islem" == --cron-kaldir ]] && ! grep -q ' # CronBack-rapor$' "$gecici/eski"; then
        echo "zaten günlük rapor görevin yok"
        log_yaz "cron" basarili "zaten günlük rapor görevin yok"
        return 0
    fi

    # sadece kendi satırımızı çıkaralım ki aynı görev iki kere eklenmesin
    sed '/ # CronBack-rapor$/d' "$gecici/eski" > "$gecici/yeni" || return 1
    if [[ "$islem" == --cron-ekle ]]; then
        echo "0 8 * * * cd '$klasor' && /bin/bash '$proje_dizini/cronback.sh' --rapor . # CronBack-rapor" >> "$gecici/yeni" || return 1
        mesaj="her gün saat 08.00'de bu klasörün raporunu hazırlayacağım: $klasor"
    else
        mesaj="günlük rapor görevini kaldırdım"
    fi
    if ! crontab "$gecici/yeni"; then
        log_yaz "cron" hata "cron görevlerini kaydedemedim, izinlerini kontrol et"
        return 1
    fi
    echo "$mesaj"
    log_yaz "cron" basarili "$mesaj"
)
