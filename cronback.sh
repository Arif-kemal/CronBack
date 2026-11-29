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
    echo "  --yedek-al <klasör> <arşiv.tar.gz>   Sıkıştırılmış yedek oluşturur."
    elif [[ "$1" == "--icerik" ]]; then
    if [[ -z "$2" ]]; then
        echo "Kullanım: bash cronback.sh --icerik <arşiv.tar.gz>" >&2
        exit 1
    fi
    tar -tzf "$2"
    elif [[ "$1" == "--yedek-al" ]]; then
    if [[ ! -d "$2" || -z "$3" ]]; then
        echo "Kullanım: bash cronback.sh --yedek-al <mevcut-klasör> <arşiv.tar.gz>" >&2
        exit 1
    fi

    kaynak=$(realpath -e -- "$2") || exit 1
    hedef_dizin=$(realpath -e -- "$(dirname -- "$3")") || exit 1
    if [[ "$hedef_dizin" == "$kaynak" || "$hedef_dizin" == "${kaynak%/}/"* ]]; then
        echo "Yedeği kaynak klasörün dışında bir yere kaydet." >&2
        exit 1
    fi

    if [[ -e "$3" || -L "$3" ]]; then
        echo "Bu hedef zaten var: $3" >&2
        exit 1
    fi

    gecici=$(mktemp -- "$hedef_dizin/.cronback.XXXXXX") || exit 1
    trap 'rm -f -- "$gecici"' EXIT
    tar -czf "$gecici" -C "$(dirname -- "$kaynak")" -- "$(basename -- "$kaynak")" || exit 1

    if ! mv -nT -- "$gecici" "$3" || [[ -e "$gecici" ]]; then
        echo "Yedek hedefe kaydedilemedi: $3" >&2
        exit 1
    fi

    echo "Yedek oluşturuldu: $3"
fi