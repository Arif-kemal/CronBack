menu_sec() {
    if [[ "$kip" == --gui ]]; then
        zenity --list --title="CronBack" --text="Bir işlem seçin" --width=400 --height=400 \
            --column="No" --column="İşlem" --print-column=1 "$@"
    else
        whiptail --title "CronBack" --menu "Bir işlem seçin" 18 62 8 "$@" 3>&1 1>&2 2>&3
    fi
}

yol_iste() {
    if [[ "$kip" == --tui ]]; then
        whiptail --title "CronBack" --inputbox "$1" 10 70 "$PWD/" 3>&1 1>&2 2>&3
        return
    fi
    case "$2" in
        dizin) zenity --file-selection --directory --title="$1" ;;
        dosya) zenity --file-selection --title="$1" ;;
        hedef) zenity --entry --title="CronBack" --text="$1" --entry-text="$PWD/geri-yuklenen" ;;
    esac
}

sonucu_goster() {
    if [[ "$kip" == --gui ]]; then
        printf '%s\n' "$1" | zenity --text-info --title="CronBack" --width=600 --height=350
    else
        whiptail --title "CronBack" --scrolltext --msgbox "$1" 20 75
    fi
}

menu() {
    local kip="$1" secim yol hedef sonuc
    local -a islemler=(
        1 "Yedek al"
        2 "Arşiv içeriğini listele"
        3 "Yedeği doğrula"
        4 "Geri yükle"
        5 "Rapor oluştur"
        6 "Günlük rapor ekle"
        7 "Günlük raporu kaldır"
        8 "Çıkış"
    )
    local -a komutlar=("" --yedek-al --icerik --dogrula --geri-yukle --rapor --cron-ekle --cron-kaldir)
    local -a bilgiler

    while secim=$(menu_sec "${islemler[@]}"); do
        bilgiler=()
        case "$secim" in
            1|5|6)
                yol=$(yol_iste "Klasör seçin" dizin) || continue
                bilgiler=("$yol")
                ;;
            2|3|4)
                yol=$(yol_iste "Arşiv dosyasını seçin" dosya) || continue
                bilgiler=("$yol")
                if [[ "$secim" == 4 ]]; then
                    hedef=$(yol_iste "Yeni klasörün yolunu yazın" hedef) || continue
                    bilgiler+=("$hedef")
                fi
                ;;
            7) ;;
            *) break ;;
        esac
        if ! sonuc=$(calistir "${komutlar[secim]}" "${bilgiler[@]}" 2>&1); then
            sonuc="İşlem tamamlanamadı. $sonuc"
        fi
        sonucu_goster "$sonuc"
    done
}
