#!/bin/bash

proje_dizini=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd) || exit 1
source "$proje_dizini/yedek.sh" || exit 1
source "$proje_dizini/rapor.sh" || exit 1

yardim() {
    if [[ $# -ne 0 ]]; then
        log_yaz "Yardım" hata "Kullanım: bash cronback.sh --help"
        return 1
    fi
    cat <<'KARTAL'
                     ___         ___
                   <(###\       /###)>
   ##                \###\     /###/                ##
   ######             \###\___/###/             ######
    ##########         \#########/         ##########
     ##############____/#########\____##############
      #############################################
       ###### ############################# ######
         ####  ###########################  ####
           ##    ########## ### #########    ##
                   #######  ###  #######
                     ####  #####  ####
                       #  #######  #
                          #######
                           #####
                            ###
                             #
KARTAL
    echo
    echo "CronBack - Yedekleme ve Geri Yükleme Aracı"
    echo "Seçilen klasörlerin sıkıştırılmış yedeğini oluşturur ve geri yükler."
    echo
    echo "Kullanım: bash cronback.sh <seçenek>"
    echo
    echo "Seçenekler"
    echo "  --help   Bu yardım ekranını gösterir"
    echo "  --icerik <arşiv.tar.gz>   Arşivdeki dosyaları listeler."
    echo "  --yedek-al <klasör> [arşiv.tar.gz]   Sıkıştırılmış yedek oluşturur."
    echo "  --dogrula <arşiv.tar.gz>   Arşivi kayıtlı SHA-256 özetiyle doğrular."
    echo "  --geri-yukle <arşiv.tar.gz> <hedef-klasör>   Yedeği yeni bir klasöre geri yükler."
    echo "  --rapor <dizin>   Yedek raporunu gösterir ve rapor.txt dosyasına kaydeder."
    echo "  --cron-ekle <dizin>   Her gün 09.00’da bu dizinde rapor oluşturur."
    echo "  --cron-kaldir   Otomatik raporu kaldırır."
    log_yaz "Yardım" basarili "Yardım ekranı gösterildi."
}

log_yaz() {
    local islem="$1" sonuc="$2" mesaj="$3" tarih baslangic kayit
    local tarih_bicimi='^\[[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}\] $'

    if [[ "$sonuc" == hata ]]; then
        printf '%s\n' "$mesaj" >&2
        mesaj="Hata: $mesaj"
    fi
    if [[ -L cronback.log || ( -e cronback.log && ! -f cronback.log ) ]]; then
        echo "Günlük dosyasına yazılamadı: cronback.log" >&2
        return 0
    fi
    # Başka bir dosyaya günlük ekleme.
    if [[ -s cronback.log ]]; then
        if ! IFS= read -r -n 22 baslangic < cronback.log || [[ ! "$baslangic" =~ $tarih_bicimi ]]; then
            echo "Mevcut dosya günlük biçiminde değil: cronback.log" >&2
            return 0
        fi
    fi
    if ! tarih=$(date '+%Y-%m-%d %H:%M:%S'); then
        echo "Günlük için tarih alınamadı." >&2
        return 0
    fi
    kayit="[$tarih] $islem - ${mesaj//$'\n'/\\n}"
    if [[ "$sonuc" == hata ]]; then
        printf '%s\n' "$kayit" 2>> cronback.log >&2
    else
        printf '%s\n' "$kayit" >> cronback.log
    fi
    return 0
}

case "${1:-}" in
    --help)
        shift
        yardim "$@"
        ;;
    --yedek-al)
        shift
        yedekle "$@"
        ;;
    --icerik)
        shift
        icerik_goster "$@"
        ;;
    --dogrula)
        shift
        yedek_dogru_mu "$@"
        ;;
    --geri-yukle)
        shift
        geri_yukle "$@"
        ;;
    --rapor)
        shift
        rapor_olustur "$@"
        ;;
    --cron-ekle|--cron-kaldir)
        islem=${1#--cron-}
        shift
        cron_ayarla "$islem" "$@"
        ;;
    "")
        log_yaz "Komut seçimi" hata "Komut belirtilmedi. Yardım için --help kullanın."
        exit 1
        ;;
    *)
        log_yaz "Komut seçimi" hata "Bilinmeyen komut: $1. Yardım için --help kullanın."
        exit 1
        ;;
esac
