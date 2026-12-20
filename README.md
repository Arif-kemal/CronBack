# CronBack

CronBack ile bir klasörü yedekleyebilir, arşivin içeriğine bakabilir ve dosyalarını geri yükleyebilirsin

CronBack'i Pardus'ta nasıl kurduğumu ve kullandığımı [bu videoda](https://youtu.be/Bj872c5w6pI) sesli olarak anlattım

## Pardus için kurulum

```bash
sudo apt update
sudo apt install git bash coreutils tar gzip grep sed cron whiptail zenity
git clone https://github.com/Arif-kemal/CronBack.git
cd CronBack
./cronback.sh --help
```

CronBack'i normal kullanıcı hesabınla çalıştır

Günlük rapor için cron hizmetinin çalışması gerekiyor, durumuna `systemctl is-active cron` ile bakabilirsin

![Pardus 25 üzerinde CronBack yardım ekranı ve çift başlı kartal](gorseller/yardim.webp)

## İlk yedek

İlk denemede projeyle gelen `deneme` klasörünü yedekleyelim

```bash
./cronback.sh --yedek-al deneme
./cronback.sh --icerik deneme-*.tar.gz
./cronback.sh --dogrula deneme-*.tar.gz
./cronback.sh --geri-yukle deneme-*.tar.gz geri
cat geri/deneme/cronback-test.txt
./cronback.sh --rapor .
```

`deneme-*.tar.gz` tek bir arşivle eşleşmeli, birden fazla yedek varsa dosyanın tam adını yaz

Geri yüklerken henüz oluşturmadığın bir klasör adı seç

![Terminalde yedekleme, doğrulama, geri yükleme ve rapor](gorseller/yedek.svg)

## Yedekler nereye kaydedilir?

- Arşiv ve özeti çalıştığın klasöre kaydedilir, yedeğini aldığın klasörün dışında olman gerekiyor
- [ayarlar.conf](ayarlar.conf) dosyasındaki `yedek_sayisi=5` her kaynak klasör için son beş otomatik yedeği tutar, bu değer 1 ile 9999 arasında olabilir
- Aynı klasörün altıncı otomatik yedeğini aldığında CronBack en eski yedeği ve özetini siler, silinen dosyanın adını ekranda gösterir
- Yedeğe kendin ad vermek istersen `./cronback.sh --yedek-al deneme proje.tar.gz` yazabilirsin, bu yedek otomatik temizliğe girmez
- Geri yüklemeden önce `--dogrula` ile arşivin SHA-256 özetini kayıtlı değerle karşılaştırabilirsin

CronBack hangi yedeğin hangi klasöre ait olduğunu `.cronback-kayit/` içindeki kayıtlardan takip eder

## Menüler

| Kip | Başlatma | Kullanım |
| --- | --- | --- |
| Komut satırı | `./cronback.sh --help` | Komutları penceresiz çalıştırabilirsin |
| Terminal | `./cronback.sh --tui` | Ok tuşlarıyla işlemi seç, Enter ile onayla ve yolu yaz |
| Grafik | `./cronback.sh --gui` | İşlemi seçip Tamam'a bas, ardından klasörü veya arşivi seç |

İki menüde de **yedekle** ile `deneme` klasörünü seçebilirsin

**arşivde ne var**, **yedek doğru mu?** ve **geri yükle** için `.tar.gz` ile biten dosyayı seç

CronBack doğrulama sırasında yanındaki `.sha256` dosyasını kendisi bulur

Geri yüklerken yeni bir klasör adı yaz

## Rapor ve günlük

`./cronback.sh --rapor .` ile bulunduğun klasördeki `.tar.gz` dosyalarını, boyutlarını ve kalan disk alanını görebilirsin

Son rapor `rapor.txt` dosyasında, tarihli işlemler ve hatalar `cronback.log` dosyasında tutulur

Günlük raporu ekleyip kaydı kontrol edelim

```bash
./cronback.sh --cron-ekle .
crontab -l
```

CronBack her gün saat 08.00'de seçtiğin klasörün raporunu hazırlar

Eski görevi 09.00'a ayarladıysan aynı klasör için **günlük rapor ekle** seçeneğini tekrar kullan

Saat güncellenir ve tek görev kalır

Görevi kaldırmak için `./cronback.sh --cron-kaldir` komutunu kullan

## Zorunlu özellikler

| No | Özellik | Dosya ve satır | Uygulama |
| --- | --- | --- | --- |
| 1 | Üç çalışma kipi | [cronback.sh 110–171](cronback.sh#L110-L171), [arayuz.sh 1–78](arayuz.sh#L1-L78) | CLI, Whiptail ve Zenity aynı işlevleri çağırır |
| 2 | Cron ile zamanlama | [rapor.sh 69–126](rapor.sh#L69-L126) | Günlük rapor görevini ekler ve kaldırır |
| 3 | Günlük | [cronback.sh 56–98](cronback.sh#L56-L98) | Tarihli kayıtları `>>` ve `2>>` ile yazar |
| 4 | Fonksiyonlar | [yedek.sh 69–263](yedek.sh#L69-L263) | Yedekleme, listeleme, doğrulama ve geri yükleme ayrı fonksiyonlardır |
| 5 | Koşul ve döngü | [arayuz.sh 53–77](arayuz.sh#L53-L77), [rapor.sh 28–40](rapor.sh#L28-L40) | Menüde `while`, `case`, `if` ve raporda `for` kullanılır |
| 6 | Dizi | [rapor.sh 24–45](rapor.sh#L24-L45) | Arşivleri ve rapor satırlarını dizilerde tutar |
| 7 | Pipe zinciri | [rapor.sh 19](rapor.sh#L19) | `df`, `tail` ve `grep` ile kalan alanı alır |
| 8 | Düzenli ifade | [rapor.sh 19](rapor.sh#L19) | `grep -oE` ile son sütundaki değeri seçer |
| 9 | Ayarlar | [ayarlar.conf 1](ayarlar.conf#L1), [yedek.sh 1–12](yedek.sh#L1-L12) | Saklanacak yedek sayısını okur |
| 10 | Hata kontrolü | [cronback.sh 100–150](cronback.sh#L100-L150), [yedek.sh 69–149](yedek.sh#L69-L149) | Eksik komut, yanlış girdi, izin ve arşivleme hatalarını kontrol eder |
