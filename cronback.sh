if [[ "$1" == "--help" ]];then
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
    echo "Kullanım:bash cronback.sh <seçenek>"
    echo
    echo "Seçenekler"
    echo "  --help   Bu yardım ekranını gösterir"
    echo "  --icerik <arşiv.tar.gz>   Arşivdeki dosyaları listeler."
    echo "  --yedek-al <klasör> [arşiv.tar.gz]   Sıkıştırılmış yedek oluşturur."
    echo "  --dogrula <arşiv.tar.gz>   Arşivi kayıtlı SHA-256 özetiyle doğrular."
    echo "  --geri-yukle <arşiv.tar.gz> <hedef-klasör>   Yedeği yeni bir klasöre geri yükler."
    elif [[ "$1" == "--icerik" ]]; then
    if [[ -z "$2" ]]; then
        echo "Kullanım: bash cronback.sh --icerik <arşiv.tar.gz>" >&2
        exit 1
    fi
    tar -tzf "$2"
    elif [[ "$1" == "--yedek-al" ]]; then
    if [[ ! -d "$2" ]]; then
        echo "Kullanım: bash cronback.sh --yedek-al <mevcut-klasör> [arşiv.tar.gz]" >&2
        exit 1
    fi
    kaynak=$(realpath -e -- "$2") || exit 1
    kaynak_adi=$(basename -- "$kaynak")
    hedef="$3"
    if [[ -z "$hedef" ]]; then
        tarih=$(date +%Y-%m-%d_%H%M%S) || exit 1
        hedef="$kaynak_adi-$tarih.tar.gz"
    fi
    hedef_dizin=$(realpath -e -- "$(dirname -- "$hedef")") || exit 1
    if [[ "$hedef_dizin" == "$kaynak" || "$hedef_dizin" == "${kaynak%/}/"* ]]; then
        echo "Yedeği kaynak klasörün dışında bir yere kaydet." >&2
        exit 1
    fi
    if [[ -e "$hedef" || -L "$hedef" ]]; then
        echo "Bu hedef zaten var: $hedef" >&2
        exit 1
    fi
    ozet_dosyasi="$hedef.sha256"
    if [[ -e "$ozet_dosyasi" || -L "$ozet_dosyasi" ]]; then
        echo "Bu hedef zaten var: $ozet_dosyasi" >&2
        exit 1
    fi
    gecici=$(mktemp -d -- "$hedef_dizin/.cronback.XXXXXX") || exit 1
    trap 'rm -rf -- "$gecici"' EXIT
    gecici_arsiv="$gecici/arsiv.tar.gz"
    gecici_ozet="$gecici/arsiv.tar.gz.sha256"
    umask 077
    tar -czf "$gecici_arsiv" -C "$(dirname -- "$kaynak")" -- "$kaynak_adi" || exit 1
    ozet_ciktisi=$(sha256sum < "$gecici_arsiv") || exit 1
    ozet="${ozet_ciktisi%% *}"
    printf '%s\n' "$ozet" > "$gecici_ozet" || exit 1

    # Arşiv hedefe taşındığında özeti de hazır olsun.
    if ! mv -nT -- "$gecici_ozet" "$ozet_dosyasi" || [[ -e "$gecici_ozet" ]]; then
        echo "SHA-256 özeti kaydedilemedi: $ozet_dosyasi" >&2
        exit 1
    fi
    if ! mv -nT -- "$gecici_arsiv" "$hedef" || [[ -e "$gecici_arsiv" ]]; then
        rm -f -- "$ozet_dosyasi"
        echo "Yedek hedefe kaydedilemedi: $hedef" >&2
        exit 1
    fi
    echo "Yedek oluşturuldu: $hedef"
    elif [[ "$1" == "--dogrula" ]]; then
    arsiv="$2"
    if [[ -z "$arsiv" ]]; then
        echo "Kullanım: bash cronback.sh --dogrula <arşiv.tar.gz>" >&2
        exit 1
    fi
    if [[ ! -f "$arsiv" ]]; then
        echo "Arşiv bulunamadı: $arsiv" >&2
        exit 1
    fi
    ozet_dosyasi="$arsiv.sha256"
    if [[ ! -e "$ozet_dosyasi" ]]; then
        echo "Kayıtlı SHA-256 özeti yok: $arsiv" >&2
        exit 1
    fi
    if [[ ! -f "$ozet_dosyasi" ]] ||
       [[ "$(wc -c 2>/dev/null < "$ozet_dosyasi")" != 65 ]] ||
       ! IFS= read -r kayitli_ozet 2>/dev/null < "$ozet_dosyasi" ||
       [[ ! "$kayitli_ozet" =~ ^[0-9a-fA-F]{64}$ ]]; then
        echo "SHA-256 özet dosyası geçersiz: $ozet_dosyasi" >&2
        exit 1
    fi
    ozet_ciktisi=$(sha256sum < "$arsiv") || exit 1
    guncel_ozet="${ozet_ciktisi%% *}"
    if [[ "${kayitli_ozet,,}" == "$guncel_ozet" ]]; then
        echo "SHA-256 eşleşti: $arsiv"
        exit 0
    fi
    echo "SHA-256 eşleşmedi: $arsiv" >&2
    exit 1
    elif [[ "$1" == "--geri-yukle" ]]; then
    if [[ -z "$2" || -z "$3" ]]; then
        echo "Arşiv ve hedef klasör belirtilmeli." >&2
        echo "Kullanım: bash cronback.sh --geri-yukle <arşiv.tar.gz> <hedef-klasör>" >&2
        exit 1
    fi
    if [[ ! -f "$2" ]]; then
        echo "Arşiv bulunamadı: $2" >&2
        exit 1
    fi
    hedef_dizin=$(dirname -- "$3")
    hedef="$hedef_dizin/$(basename -- "$3")"
    if [[ -e "$hedef" || -L "$hedef" ]]; then
        echo "Bu hedef zaten var: $3" >&2
        exit 1
    fi
    gecici=$(mktemp -d -- "$hedef_dizin/.cronback.XXXXXX") || exit 1
    trap 'rm -rf -- "$gecici"' EXIT
    if ! tar -xzf - -C "$gecici" < "$2"; then
        echo "Arşiv geri yüklenemedi: $2" >&2
        exit 1
    fi
    if ! mv -nT -- "$gecici" "$hedef" || [[ -d "$gecici" ]]; then
        echo "Yedek hedefe geri yüklenemedi: $3" >&2
        exit 1
    fi
    echo "Yedek geri yüklendi: $3"
fi
