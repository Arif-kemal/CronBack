# CronBack

CronBack, bir klasörü tarihli bir `.tar.gz` dosyasına yedekleyen Bash uygulamasıdır. Arşivin içeriğini listeleyebilir, SHA-256 özetini kontrol edebilir ve dosyaları yeni bir klasöre geri yükleyebilirsiniz.

## Pardus için kurulum

```bash
sudo apt update
sudo apt install git bash coreutils tar gzip grep sed cron whiptail zenity
git clone https://github.com/Arif-kemal/CronBack.git
cd CronBack
./cronback.sh --help
```

Komutları normal kullanıcı hesabınızla çalıştırın. Otomatik rapor için cron hizmetinin çalışması gerekir. Durumunu `systemctl is-active cron` ile kontrol edebilirsiniz.

![CronBack yardım ekranı](gorseller/yardim.svg)

## İlk yedek

Depodaki `deneme` klasöründe küçük bir metin dosyası var. İlk deneme için proje dizininde şu komutları çalıştırın.

```bash
./cronback.sh --yedek-al deneme
./cronback.sh --icerik deneme-*.tar.gz
./cronback.sh --dogrula deneme-*.tar.gz
./cronback.sh --geri-yukle deneme-*.tar.gz geri
cat geri/deneme/cronback-test.txt
./cronback.sh --rapor .
```

`deneme-*.tar.gz` tek bir arşivle eşleşmelidir. Birden fazla yedek varsa istediğiniz dosyanın tam adını yazın. Geri yüklerken henüz var olmayan bir hedef klasör seçin.

![Terminalde yedekleme, doğrulama, geri yükleme ve rapor](gorseller/yedek.svg)

## Yedekler nereye kaydedilir?

- Otomatik ad verilen arşiv ve yanındaki `.sha256` dosyası komutu çalıştırdığınız dizine kaydedilir. Bu dizin, yedeklediğiniz klasörün dışında olmalıdır.
- [ayarlar.conf](ayarlar.conf) içindeki `yedek_sayisi=5`, her kaynak klasör için son beş otomatik yedeği tutar. Değeri 1 ile 9999 arasında seçebilirsiniz.
- Yeni yedek kaydedilince sınırı aşan eski arşivler ve özetleri silinir. CronBack hangi arşivin hangi kaynaktan geldiğini aynı dizindeki `.cronback-kayit/` klasöründen takip eder.
- Özel ad vermek için `./cronback.sh --yedek-al deneme proje.tar.gz` kullanın. Özel ad verdiğiniz arşivler otomatik temizliğe girmez.
- `--dogrula` arşivin güncel özetiyle kayıtlı özeti karşılaştırır. Geri yüklemeden önce bu komutu ayrıca çalıştırın.

## Menüler

| Kip | Başlatma | Kullanım |
| --- | --- | --- |
| Komut satırı | `./cronback.sh --help` | Seçenekleri gösterir. İşlemler pencere açmadan çalışır. |
| Terminal | `./cronback.sh --tui` | Ok tuşlarıyla işlemi seçin, Enter ile onaylayın ve yolu yazın. |
| Grafik | `./cronback.sh --gui` | Masaüstünde işlemi seçip Tamam'a basın. Açılan pencereden klasörü veya arşivi seçin. |

Her iki menüde de **Yedek al** ile `deneme` klasörünü seçebilirsiniz. Ardından **Yedeği doğrula** ile oluşan arşivi seçin. **Geri yükle** seçeneğinde yeni klasörün yolunu yazın. Menüdeki işlemler de komut satırındaki `calistir` fonksiyonuna gider.

## Rapor ve günlük

`./cronback.sh --rapor .` bulunduğunuz dizindeki `.tar.gz` dosyalarını, boyutlarını ve kalan disk alanını gösterir. Son rapor `rapor.txt` dosyasına, tarihli işlem ve hata kayıtları `cronback.log` dosyasına yazılır.

Günlük raporu kurmak ve kaydı görmek için aşağıdaki komutları kullanın.

```bash
./cronback.sh --cron-ekle .
crontab -l
```

Her gün saat 09.00'da seçilen dizinde rapor oluşturulur. Aynı komutu başka bir dizinle çalıştırırsanız görev güncellenir. Görevi kaldırmak için `./cronback.sh --cron-kaldir` komutunu kullanın.

## Zorunlu özellikler

| No | Özellik | Dosya ve satır | Uygulama |
| --- | --- | --- | --- |
| 1 | Üç çalışma kipi | [cronback.sh 96–159](cronback.sh#L96-L159), [arayuz.sh 1–68](arayuz.sh#L1-L68) | CLI, Whiptail ve Zenity aynı işlevleri çağırır. |
| 2 | Cron ile zamanlama | [rapor.sh 67–105](rapor.sh#L67-L105) | Günlük rapor görevini ekler ve kaldırır. |
| 3 | Günlük | [cronback.sh 53–84](cronback.sh#L53-L84) | Tarihli kayıtları `>>` ve `2>>` ile yazar. |
| 4 | Fonksiyonlar | [yedek.sh 40–220](yedek.sh#L40-L220) | Yedekleme, listeleme, doğrulama ve geri yükleme ayrı fonksiyonlardır. |
| 5 | Koşul ve döngü | [arayuz.sh 45–67](arayuz.sh#L45-L67), [rapor.sh 27–39](rapor.sh#L27-L39) | Menüde `while`, `case`, `if` ve raporda `for` kullanılır. |
| 6 | Dizi | [rapor.sh 24–41](rapor.sh#L24-L41) | Arşivleri ve rapor satırlarını dizilerde tutar. |
| 7 | Pipe zinciri | [rapor.sh 19](rapor.sh#L19) | `df`, `tail` ve `grep` ile kalan alanı alır. |
| 8 | Düzenli ifade | [rapor.sh 19](rapor.sh#L19) | `grep -oE` ile son sütundaki değeri seçer. |
| 9 | Ayarlar | [ayarlar.conf 1](ayarlar.conf#L1), [yedek.sh 1–9](yedek.sh#L1-L9) | Saklanacak yedek sayısını okur. |
| 10 | Hata kontrolü | [cronback.sh 86–139](cronback.sh#L86-L139), [yedek.sh 40–100](yedek.sh#L40-L100) | Eksik komut, yanlış girdi, izin ve arşivleme hatalarını kontrol eder. |
