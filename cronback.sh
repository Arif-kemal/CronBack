#!/bin/bash

betik=${BASH_SOURCE[0]}
[[ "$betik" == */* ]] || betik="./$betik"
proje_dizini=$(cd -- "${betik%/*}" && pwd) || exit 1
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
    echo "  --tui   Terminal menüsünü açar."
    echo "  --gui   Grafik menüyü açar."
    log_yaz "Yardım" basarili "Yardım ekranı gösterildi."
}

log_yaz() {
    local islem="$1" sonuc="$2" mesaj="$3" tarih baslangic kayit
    local tarih_bicimi='^\[[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}\] $'

    if [[ "$sonuc" == hata ]]; then
        printf '%s\n' "$mesaj" >&2
        mesaj="Hata: $mesaj"
    fi
    if [[ -L cronback.log || ( -e cronback.log && ( ! -f cronback.log || ! -w cronback.log ) ) ||
          ( ! -e cronback.log && ! -w . ) ]]; then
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

komutlari_kontrol_et() {
    local komut
    for komut in "$@"; do
        if ! command -v "$komut" >/dev/null; then
            log_yaz "Bağımlılık" hata "Gerekli komut bulunamadı: $komut"
            return 1
        fi
    done
}

calistir() {
    local secim="${1:-}"
    if [[ $# -gt 0 ]]; then
        shift
    fi
    case "$secim" in
        --help)
            yardim "$@"
            ;;
        --yedek-al)
            komutlari_kontrol_et tar gzip sha256sum realpath dirname basename mktemp mv rm mkdir || return 1
            yedekle "$@"
            ;;
        --icerik)
            komutlari_kontrol_et tar gzip || return 1
            icerik_goster "$@"
            ;;
        --dogrula)
            komutlari_kontrol_et sha256sum wc || return 1
            yedek_dogru_mu "$@"
            ;;
        --geri-yukle)
            komutlari_kontrol_et tar gzip dirname basename mktemp mv rm || return 1
            geri_yukle "$@"
            ;;
        --rapor)
            komutlari_kontrol_et df tail grep stat mktemp mv rm || return 1
            rapor_olustur "$@"
            ;;
        --cron-ekle|--cron-kaldir)
            komutlari_kontrol_et crontab realpath mktemp grep sed rm || return 1
            cron_ayarla "${secim#--cron-}" "$@"
            ;;
        "")
            log_yaz "Komut seçimi" hata "Komut belirtilmedi. Yardım için --help kullanın."
            return 1
            ;;
        *)
            log_yaz "Komut seçimi" hata "Bilinmeyen komut: $secim. Yardım için --help kullanın."
            return 1
            ;;
    esac
}

komutlari_kontrol_et date cat || exit 1
if [[ "${1:-}" == --tui || "${1:-}" == --gui ]]; then
    if [[ $# -ne 1 ]]; then
        log_yaz "Menü" hata "Menü seçeneğini tek başına kullanın."
        exit 1
    fi
    if [[ "$1" == --gui ]]; then
        komutlari_kontrol_et zenity || exit 1
        if [[ -z "$DISPLAY" && -z "$WAYLAND_DISPLAY" ]]; then
            log_yaz "Menü" hata "Grafik oturum bulunamadı. Terminal için --tui kullanın."
            exit 1
        fi
    else
        komutlari_kontrol_et whiptail || exit 1
    fi
    source "$proje_dizini/arayuz.sh" || exit 1
    menu "$1"
else
    calistir "$@"
fi
