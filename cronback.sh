#!/bin/bash

# başka bir klasörden çalıştırınca da dosyaları bulalım
betik=${BASH_SOURCE[0]}
if [[ "$betik" != */* ]]; then
    betik="./$betik"
fi
proje_dizini=$(CDPATH= cd -- "${betik%/*}" && pwd) || exit 1
source "$proje_dizini/yedek.sh" || exit 1
source "$proje_dizini/rapor.sh" || exit 1

yardim() {
    if (( $# != 0 )); then
        log_yaz "yardım" hata "kullanım: bash cronback.sh --help"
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
    cat <<'YARDIM'

CronBack

kullanım: bash cronback.sh <seçenek>

  --yedek-al <klasör> [arşiv.tar.gz]        klasörü yedekle
  --icerik <arşiv.tar.gz>                   arşivde ne var
  --dogrula <arşiv.tar.gz>                  yedeğin SHA-256 özetini kontrol et
  --geri-yukle <arşiv.tar.gz> <yeni-klasör> yedeği geri yükle
  --rapor <klasör>                          raporu göster ve rapor.txt'ye yaz
  --cron-ekle <klasör>                      her gün saat 08.00'de rapor oluştur
  --cron-kaldir                             günlük raporu kaldır
  --tui                                     terminal menüsünü aç
  --gui                                     grafik menüyü aç
  --help                                    bu ekranı göster
YARDIM
    log_yaz "yardım" basarili "yardım ekranını açtım"
}

log_yaz() {
    local islem="$1" sonuc="$2" mesaj="$3" tarih baslangic kayit
    local tarih_bicimi='^\[[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}\] $'

    if [[ "$sonuc" == hata ]]; then
        printf '%s\n' "$mesaj" >&2
        mesaj="hata: $mesaj"
    fi

    # günlük yazılamasa da asıl işlemin sonucu değişmesin
    if [[ -L cronback.log || ( -e cronback.log && ! -f cronback.log ) ]]; then
        echo "cronback.log normal bir dosya değil" >&2
        return 0
    fi
    if [[ -e cronback.log && ! -w cronback.log ]]; then
        echo "cronback.log dosyasına yazma iznin yok" >&2
        return 0
    fi
    if [[ ! -e cronback.log && ! -w . ]]; then
        echo "bu klasörde cronback.log dosyasını oluşturamıyorum" >&2
        return 0
    fi

    # aynı isimde başka bir dosya varsa sonuna ekleme yapmayalım
    if [[ -s cronback.log ]]; then
        if ! IFS= read -r -n 22 baslangic < cronback.log || [[ ! "$baslangic" =~ $tarih_bicimi ]]; then
            echo "cronback.log günlük dosyasına benzemiyor" >&2
            return 0
        fi
    fi
    if ! tarih=$(date '+%Y-%m-%d %H:%M:%S'); then
        echo "günlük için tarihi alamadım" >&2
        return 0
    fi
    # her işlem günlükte tek satır olsun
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
            log_yaz "komut" hata "$komut komutunu bulamadım"
            return 1
        fi
    done
}

calistir() {
    local secim="$1"
    if [[ -z "$secim" ]]; then
        log_yaz "komut" hata "bir seçenek yaz, komutları görmek için --help kullan"
        return 1
    fi
    shift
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
            cron_ayarla "$secim" "$@"
            ;;
        *)
            log_yaz "komut" hata "$secim diye bir seçenek yok, yardım için --help kullan"
            return 1
            ;;
    esac
}

komutlari_kontrol_et date cat || exit 1
if [[ "$1" == --tui || "$1" == --gui ]]; then
    if (( $# != 1 )); then
        log_yaz "menü" hata "$1 seçeneğini tek başına kullan"
        exit 1
    fi
    if [[ "$1" == --gui ]]; then
        komutlari_kontrol_et zenity || exit 1
        if [[ -z "$DISPLAY" && -z "$WAYLAND_DISPLAY" ]]; then
            log_yaz "menü" hata "grafik menüyü açamıyorum, terminalde --tui kullanabilirsin"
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
