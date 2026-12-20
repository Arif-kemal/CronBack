menu_sec() {
    if [[ "$kip" == --gui ]]; then
        zenity --list --title="CronBack" --text="hangi işlemi yapalım?" --width=400 --height=400 \
            --column="No" --column="İşlem" --print-column=1 "$@"
    else
        # whiptail seçimi hata çıkışına yazıyor, burada onu okuyoruz
        whiptail --title "CronBack" --menu "hangi işlemi yapalım?" 18 62 8 "$@" 3>&1 1>&2 2>&3
    fi
}

yol_iste() {
    local soru="$1" tur="$2" yol="$PWD/"
    if [[ "$tur" == hedef ]]; then
        yol="$PWD/geri-yuklenen"
    fi
    if [[ "$kip" == --tui ]]; then
        whiptail --title "CronBack" --inputbox "$soru" 10 70 "$yol" 3>&1 1>&2 2>&3
        return
    fi
    case "$tur" in
        klasor) zenity --file-selection --directory --title="$soru" ;;
        dosya) zenity --file-selection --title="$soru" --filename="$PWD/" \
                    --file-filter="yedekler | *.tar.gz" ;;
        hedef) zenity --entry --title="CronBack" --text="$soru" --entry-text="$yol" ;;
    esac
}

sonucu_goster() {
    if [[ "$kip" == --gui ]]; then
        printf '%s\n' "$1" | zenity --text-info --title="CronBack" --width=600 --height=350
    elif [[ "$1" == *$'\n'* ]]; then
        whiptail --title "CronBack" --scrolltext --msgbox "$1" 20 75
    else
        whiptail --title "CronBack" --msgbox "$1" 10 75
    fi
}

menu() {
    local kip="$1" secim yol hedef sonuc
    local islemler=(
        1 "yedekle"
        2 "arşivde ne var"
        3 "yedek doğru mu?"
        4 "geri yükle"
        5 "rapor oluştur"
        6 "günlük rapor ekle"
        7 "günlük raporu kaldır"
        8 "çıkış"
    )
    local komutlar=([1]=--yedek-al --icerik --dogrula --geri-yukle --rapor --cron-ekle --cron-kaldir)
    local yollar

    while secim=$(menu_sec "${islemler[@]}"); do
        case "$secim" in
            1|5|6)
                yol=$(yol_iste "klasör seç" klasor) || continue
                yollar=("$yol")
                ;;
            2|3|4)
                yol=$(yol_iste "yedek dosyanı seç (*.tar.gz)" dosya) || continue
                yollar=("$yol")
                ;;
            7) yollar=() ;;
            *) break ;;
        esac
        if [[ "$secim" == 4 ]]; then
            hedef=$(yol_iste "yeni klasörün yolunu yaz" hedef) || continue
            yollar+=("$hedef")
        fi

        if ! sonuc=$(calistir "${komutlar[secim]}" "${yollar[@]}" 2>&1); then
            if [[ -z "$sonuc" ]]; then
                sonuc="bu işlemi tamamlayamadım"
            fi
        fi
        sonucu_goster "$sonuc"
    done
}
