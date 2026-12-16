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
    log_yaz "Yardım" basarili "Yardım ekranı gösterildi."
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
    kaynak_adi=$(basename -- "$kaynak")
    hedef="${2:-}"
    if [[ -z "$hedef" ]]; then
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
)

icerik_goster() {
    local arsiv="${1:-}"

    if [[ $# -ne 1 || -z "$arsiv" ]]; then
        log_yaz "İçerik listeleme" hata "Kullanım: bash cronback.sh --icerik <arşiv.tar.gz>"
        return 1
    fi
    if ! tar -tzf "$arsiv"; then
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
    if [[ ! -f "$arsiv" ]]; then
        log_yaz "SHA-256 doğrulaması" hata "Arşiv bulunamadı: $arsiv"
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
    if [[ ! -f "$arsiv" ]]; then
        log_yaz "Geri yükleme" hata "Arşiv bulunamadı: $arsiv"
        return 1
    fi
    hedef_dizin=$(dirname -- "$hedef")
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
    "")
        log_yaz "Komut seçimi" hata "Komut belirtilmedi. Yardım için --help kullanın."
        exit 1
        ;;
    *)
        log_yaz "Komut seçimi" hata "Bilinmeyen komut: $1. Yardım için --help kullanın."
        exit 1
        ;;
esac
