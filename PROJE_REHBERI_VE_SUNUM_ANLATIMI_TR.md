# PharmaCore — Eczane Yönetim Veritabanı Sistemi
## Baştan Sona Proje Rehberi, Mimari Özeti ve Canlı Web Sunumu Anlatımı

- **Hazırlayanlar:** Ömer Eren Özoğlu (`251504001`) & Dilara Arıkan (`231504005`)
- **Proje Konusu:** #11 — Pharmacy Management Database (*Fundamentals of Database Systems*, Elmasri & Navathe, 7th Ed.)
- **Sunum Tarzı:** Doğrudan çalışan **Web Sitesi (`http://127.0.0.1:5050`)** + **Klasör / Dizin Tanıtımı** (~3.5 – 4 Dakika, hızlı ve akıcı)

---

## 1. Hangi Program / Teknoloji Ne İçin ve Nerede Kullanıldı?

Hocaya *"Ne kullandınız?"* dediğinde vereceğin en net tablo:

| Program / Teknoloji | Projede Ne İşe Yarıyor? | Nerede Kullanıldı? | Neden Bunu Seçtik? |
| :--- | :--- | :--- | :--- |
| **SQLite 3** (`pharmacy.db`) | Ana ilişkisel veritabanı motoru (11 tablo, 4 view, 4 trigger, PK/FK/CHECK/UNIQUE) | `Database.sql`, `pharmacy.db`, `Source_Code/init_db.py`, `Source_Code/app.py` | Sıfır kurulumla her bilgisayarda tek tıkla çalışır; `PRAGMA foreign_keys = ON` ile tam ilişkisel bütünlük sağlar. |
| **MySQL 8.0+ Scripti** | Aynı şema, view, trigger ve sorguların MySQL sunucusu uyumlu sürümü | `Database_MySQL.sql` | Proje MySQL'de değerlendirilmek istenirse doğrudan `mysql < Database_MySQL.sql` ile çalışabilmesi için. |
| **Python 3** | Arka uç (backend) mantığı, veritabanı kurulum scripti ve otomatik test paketi | `Source_Code/app.py`, `init_db.py`, `run_tests.py` | Hem veritabanı bağlantısı (`sqlite3` yerleşik) hem web sunucusu hem test otomasyonu tek dilde temiz yürür. |
| **Flask** (Python Web Framework) | Tarayıcıdan açılan web uygulamasını çalıştırır, sayfaları ve form işlemlerini yönetir | `Source_Code/app.py` (`http://127.0.0.1:5050`) | Hafif, hızlı, tek dosya ile tam kurumsal arayüz sunar; ekstra sunucu kurulumu gerektirmez. |
| **HTML5 + CSS3 + Hafif JavaScript (Jinja2)** | Eczacıların kod görmeden kullandığı modern web arayüzü (sepet hesaplama, reçete geçişi, filtreleme) | `Source_Code/templates/` (7 HTML dosyası) | Tamamen **offline** çalışır (dış internet/CDN bağımlılığı yok); sunumda internet gitse bile sorunsuz açılır. |
| **SVG / PNG Diyagramlar** | Elmasri & Navathe notasyonuna uygun ER, EER ve Relational Schema çizimleri | `Diagrams/` | Vektör tabanlı yüksek çözünürlüklü diyagramlar, rapora ve sunuma birebir gömüldü. |
| **Otomatik Test Suite** | Şema, kısıtlar, EER, trigger'lar, 21 SQL sorgusu ve web sayfalarını otomatik doğrular | `Source_Code/run_tests.py` → `Test_Cases/` | **17/17 PASS** kanıtı üretir. |
| **PDF Rapor & PowerPoint** | Ders teslim checklist'i için yazılı teknik rapor, README ve yedek sunum slaytları | `Project_Report.pdf`, `Presentation.pptx`, `README.pdf` | Hocaya teslim paketindeki 20/20 zorunlu maddeyi eksiksiz kapatır. |

---

## 2. Klasör ve Dosya Haritası (Hocaya Klasörü Açıp 45 Saniyede Anlatım)

Hocaya dosya gezginini veya VS Code sol menüsünü açtığında çok detaya girmeden **her klasörü/dosyayı 1 cümleyle** şöyle anlatabilirsin:

```text
Pharmacy_Management_Project/
│
├── Database.sql                          # Ana SQLite veritabanı scripti (11 tablo, 4 view, 4 trigger, veriler, 6 UPDATE, 5 DELETE, 21 SELECT)
├── Database_MySQL.sql                    # Aynı veritabanının MySQL 8.0+ (InnoDB + DELIMITER trigger) uyumlu sürümü
├── pharmacy.db                           # Database.sql'den üretilmiş hazır, dolu veritabanı dosyası
│
├── Diagrams/                             # Tasarım diyagramları (PNG + SVG)
│   ├── ER_Diagram.png / .svg             # 7 temel varlık ve ilişkiler (Chen notasyonu)
│   ├── EER_Diagram.png / .svg            # Employees -> Pharmacists / Pharmacy_Technicians (Disjoint & Total)
│   └── Relational_Schema.png / .svg      # 11 tablo, PK, 13 FK oku, UNIQUE/CHECK kısıtları
│
├── Source_Code/                          # Çalışan web uygulamasının tüm Python & HTML kodları
│   ├── app.py                            # Flask ana sunucusu: 6 sekmenin tamamı ve SQL bağlantıları burada
│   ├── init_db.py                        # Database.sql dosyasını okuyup pharmacy.db'yi sıfırdan temiz kurar
│   ├── run_tests.py                      # 16 otomatik testi çalıştırıp Test_Cases klasörüne sonuç yazar
│   ├── requirements.txt                  # Gerekli tek paket: flask
│   └── templates/                        # Web sitesinin 6 sayfalık arayüz tasarımları (base + 6 sayfa)
│       ├── base.html                     # Ortak sol menü, tasarım ve canlı uyarı rozetleri
│       ├── dashboard.html                # Ana özet ekranı
│       ├── inventory.html                # Birleşik Envanter & SKT Kontrolü (arama, sıralama, filtreleme, imha)
│       ├── prescriptions.html            # Reçete listesi ve kayıtlı hasta rehberi
│       ├── sales.html                    # Kasa / Point of Sale (çoklu sepet, müşteri yazma, yeni reçete, iade)
│       ├── reports.html                  # Hafta / Ay / Yıl / Tüm Zamanlar satış raporları
│       └── sql_console.html              # Eczacıya özel tek tıkla 21 iş raporu (Smart Reports + gizli Admin SQL)
│
├── Test_Cases/                           # Otomatik doğrulama çıktıları (17/17 PASS)
│   ├── Test_Cases_and_Results.md         # Okunaklı test sonuç tablosu
│   └── test_results.json                 # Ham test çıktısı
│
├── Screenshots/                          # Canlı uygulamadan alınmış 7 yüksek çözünürlüklü ekran görüntüsü
│
├── Project_Report.pdf                    # 17 sayfalık tam teknik rapor (3NF kanıtı, diyagramlar, SQL, testler)
├── Presentation.pptx                     # 9 slaytlık yedek PowerPoint sunumu
├── README.md / README.pdf                # Kurulum ve çalıştırma kılavuzu
└── PROJE_REHBERI_VE_SUNUM_ANLATIMI_TR.md # Şu an okuduğun Türkçe rehber ve sunum planı
```

---

## 3. Veritabanının İçi (Kısaca Bilmen Gerekenler)

### 11 Normalize Tablo (3NF & BCNF)
- **7 Ana Varlık:** `Suppliers`, `Medicines`, `Inventory`, `Customers`, `Prescriptions`, `Sales`, `Employees`
- **2 Ara Tablo (M:N İlişkiler):** `Prescription_Items` (reçete–ilaç), `Sale_Items` (satış–stok partisi)
- **2 EER Alt Sınıfı (Option 8A):**
  - `Pharmacists` — 2 lisanslı eczacı (**Ahmet Demir**, **Mehmet Kaya**). **Sadece eczacılar reçete onaylayabilir (`Prescriptions.pharmacist_id → Pharmacists`).**
  - `Pharmacy_Technicians` — 2 teknisyen (**Selin Yılmaz**, **Mert Çelik**). Kasada satış yapabilir ama veritabanı Foreign Key kuralı gereği reçete onaylayamaz!

### 4 SQL View
1. `v_expiring_medicines` — Tarihi geçmiş (*Expired*), 30 günden az (*Critical*) ve 90 günden az (*Warning*) partileri hesaplar.
2. `v_inventory_status` — İlaç bazında kullanılabilir (tarihi geçmemiş) stok ile karantina stoğunu ayırır, kritik stokta (*Low Stock*) uyarı verir.
3. `v_sales_report` — 5 tabloyu (`Sales`, `Sale_Items`, `Inventory`, `Medicines`, `Customers`, `Employees`) birleştiren detaylı satış görünümü.
4. `v_prescription_overview` — Reçete, hasta, sigorta, onaylayan eczacı lisansı ve toplam kutu sayısı özeti.

### 4 Otomatik SQL Trigger (Hepsi `Sale_Items` Üzerinde)
1. **`trg_validate_sale_stock_and_expiry` (`BEFORE INSERT`):** Satılmak istenen partinin **son kullanma tarihi geçmişse** veya **stoğu yetersizse** satışı veritabanı seviyesinde iptal eder.
2. **`trg_deduct_inventory_after_sale` (`AFTER INSERT`):** Satış onaylandığı anda satılan adedi `Inventory.quantity_in_stock` değerinden otomatik düşer.
3. **`trg_update_sale_total_after_insert` (`AFTER INSERT`):** Satış kalemlerini toplayıp `Sales.total_amount` sütununu otomatik günceller.
4. **`trg_restore_inventory_after_delete` (`AFTER DELETE`):** Müşteri ürünü iade ettiğinde (**Return**) stoğu otomatik geri ekler ve fiş toplamını düşürür.

---

## 4. Web Sitesindeki 6 Sekme Ne Yapıyor & Koddaki Karşılığı Nerede?

Sunumda web sitesini gezerken *"Bunun arka planı ne?"* diye sorulursa her sekmenin tam karşılığı aşağıda:

| Web Sekmesi | Eczacı İçin Ne Yapar? | Kod Karşılığı (`app.py` + `templates/`) | Arkada Çalışan Veritabanı Yapıları |
| :--- | :--- | :--- | :--- |
| **1. Dashboard** (`/`) | Genel özet: kullanılabilir toplam stok, SKT uyarıları, kritik stoklar, toplam ciro, kategori grafiği ve son satışlar. | `dashboard()` + `dashboard.html` | `v_expiring_medicines`, `v_inventory_status`, `Sales`, `Sale_Items` |
| **2. Point of Sale** (`/sales`) | Gerçek eczane kasası: personel seçimi (2 eczacı + 2 teknisyen), müşteri adını elle yazma (yeni müşteriyi otomatik kaydeder), 3 satış tipi (**Reçetesiz OTC**, **Kasada Yeni Reçete**, **Bekleyen Reçete**), çoklu ilaç sepeti, canlı toplam tutar ve tek tıkla iade (**Return**). | `sales()`, `create_sale()`, `return_sale_item()` + `sales.html` | `Sales`, `Sale_Items`, `Customers`, `Prescriptions`, **4 Trigger'ın tamamı** |
| **3. Prescriptions** (`/prescriptions`) | İsim yazarak hasta arama (veya yeni hastayı otomatik kaydetme), **tek reçeteye birden fazla ilaç + her ilaç için ayrı kullanım talimatı** ekleme, **`Dispense & Create Sale Automatically`** ile FEFO stok düşümünü yapıp doğrudan satış oluşturma, bekleyen reçetelerde tek tıkla *Dispense & Sell* ve canlı aramalı hasta rehberi. | `prescriptions()`, `add_prescription()`, `dispense_prescription_as_sale()` + `prescriptions.html` | `v_prescription_overview`, `Prescriptions`, `Prescription_Items`, `Sales`, `Sale_Items`, `Pharmacists`, `Customers` + **Trigger'lar** |
| **4. Inventory & Expiry** (`/inventory`) | **Tek birleşik stok ve SKT ekranı:** 4 tıklanabilir özet kart, arama, kategori/SKT/stok filtresi, **7 farklı sıralama seçeneği** (varsayılan: *tarihi geçmişler ve en yakın SKT'ler en üstte*), hızlı `+ Add` stok ekleme, tarihi geçmişler için kırmızı **Dispose** (imha) butonu, yeni ilaç/parti ekleme. | `inventory()`, `add_medicine()`, `add_batch()`, `restock_batch()`, `dispose_batch()` + `inventory.html` | `Inventory`, `Medicines`, `Suppliers`, `v_inventory_status`, `v_expiring_medicines` |
| **5. Sales Reports** (`/reports`) | **Hafta (7 gün) / Ay (30 gün) / Yıl (365 gün) / Tüm Zamanlar** filtreli gelir raporları: kategori geliri, ödeme yöntemleri, aylık gelir trendi, en çok satan ilaçlar, personel performansı ve aktif stok değeri. | `reports()` + `reports.html` | `Sales`, `Sale_Items`, `Inventory`, `Medicines`, `Employees`, `Pharmacists`, `Pharmacy_Technicians` |
| **6. Smart Reports** (`/sql`) | **Sıfır kod gören son kullanıcı rapor merkezi:** 5 kategoride tek tıkla çalışan 21 hazır iş raporu. En altta kapalı duran *Technical Details (Admin)* açılırsa arkasındaki gerçek SQL sorgusu da görünür. | `sql_console()` + `sql_console.html` | `Database.sql` Bölüm 6'daki **21 SELECT sorgusunun tamamı** (6 JOIN, 4 Aggregate, 4 Subquery) |

---

## 5. Canlı Web Sitesi + Klasör Üzerinden Adım Adım Sunum Akışı (~3.5 – 4 Dakika)

### Sunumdan 10 Saniye Önce Hazırlık
1. Terminali açıp uygulamayı başlat:
   ```powershell
   cd "project\Pharmacy_Management_Project"
   python Source_Code\app.py
   ```
2. Tarayıcıda **`http://127.0.0.1:5050`** adresini aç (tam ekran).
3. Yan pencerede `Pharmacy_Management_Project` klasörünü (veya VS Code'u) açık bırak.
*(Not: Deneme yaptıktan sonra veritabanını tertemiz ilk haline döndürmek için `python Source_Code\init_db.py` çalıştırman yeterli.)*

---

### Adım 1 — Giriş & Klasör / Tasarım Turu (**ÖMER • ~50 sn**)
*(Ekranda önce proje klasörü, ardından `Diagrams/` içindeki diyagramlar açık)*
> "Merhaba hocam, ben Ömer Eren Özoğlu, ekip arkadaşım Dilara Arıkan. 11 numaralı konu olan **Eczane Yönetim Veritabanı Sistemini (PharmaCore)** gerçek bir son kullanıcı ürünü olarak geliştirdik.
>
> Klasör yapımızdan kısaca bahsedeyim: Kök dizinde SQLite için ana **`Database.sql`** scriptimiz, MySQL uyumlu **`Database_MySQL.sql`** dosyamız ve kurulu **`pharmacy.db`** veritabanımız var. **`Diagrams/`** klasöründe Elmasri & Navathe notasyonuna uygun ER, EER ve 11 tablolu Relational Schema diyagramlarımız; **`Source_Code/`** içinde Python Flask web uygulamamız (`app.py` ve `templates/`); **`Test_Cases/`** içinde de 16'da 16 geçen otomatik test sonuçlarımız yer alıyor.
>
> Veritabanımızda 7 temel varlığa ek olarak iki M:N ara tablo ve `Employees` altında **Disjoint & Total EER** yapısıyla **2 lisanslı eczacı** (Ahmet Demir, Mehmet Kaya) ile **2 teknisyen** (Selin Yılmaz, Mert Çelik) ayırdık; tüm 11 tablomuz **3NF ve BCNF** düzeyinde."

---

### Adım 2 — Dashboard + Birleşik Inventory & Expiry (**ÖMER • ~45 sn**)
*(Tarayıcıya geç: önce **Dashboard**, sonra sol menüden **Inventory & Expiry**)*
> "Doğrudan çalışan web uygulamamızı gösterelim. **Dashboard**'da aktif stok, SKT uyarıları, kritik stoklar ve kategori bazlı satış gelirleri SQL View'larından canlı çekiliyor.
>
> Sol menüden **Inventory & Expiry** sekmesine geçtiğimizde stok yönetimiyle son kullanma tarihi kontrolünü tek ekranda birleştirdik. Burada sıralama varsayılan olarak **tarihi geçmiş ve en yakın SKT'li partileri** en üste getiriyor — örneğin *Coraspin* ve *Cipro* kırmızı vurgulu ve tek tıkla **Dispose** ile karantinadan imha edilebiliyor. Üstten kategoriye, stok durumuna, SKT'ye göre filtreleyip fiyata veya adede göre anında sıralayabiliyor, tek tıkla stok ekleyebiliyoruz. Şimdi satış ve raporlar için sözü Dilara'ya bırakıyorum."

---

### Adım 3 — Point of Sale (Canlı Trigger Şovu!) & Prescriptions (**DİLARA • ~65 sn**)
*(Tarayıcıda **Point of Sale** sekmesine tıkla)*
> "Teşekkürler Ömer. **Point of Sale** ekranını gerçek bir eczane kasası gibi tasarladık.
>
> 1. Önce veritabanı güvenlik trigger'ımızı canlı göstereyim: Ürün listesinden sonundaki **`[EXPIRED]`** (tarihi geçmiş) bir partiyi seçip *Complete Sale* dediğimde **veritabanındaki `BEFORE INSERT` trigger'ı satışı anında reddediyor** (`Cannot sell an expired medicine batch`).
> 2. Şimdi gerçek bir satış yapalım: Müşteri adını doğrudan elle yazabiliyoruz — örneğin yeni bir hasta adı yazıp **`Sale Type`** kısmından ister reçetesiz, ister **New Prescription at Counter** diyerek kasada anında reçete kodu, doktor ve onaylayan lisanslı eczacıyı (Ahmet Demir / Mehmet Kaya) seçebiliyoruz. **`+ Add Another Medicine`** ile sepete 2. ilacı ekleyip *Complete Sale* dediğimizde yeni müşteri ve reçete kaydoluyor, **`AFTER INSERT` trigger'ları** her iki partinin stoğunu otomatik düşüp fiş toplamını hesaplıyor.
> 3. Hemen alt tablodaki **Return** butonuna bastığımızda da **`AFTER DELETE` trigger'ı** iade edilen stoğu anında geri yüklüyor.
>
> **Prescriptions** sekmesinde de sadece lisanslı eczacıların onaylayabildiği tüm reçeteler ve kayıtlı hasta listemiz görünüyor."

---

### Adım 4 — Sales Reports (Hafta/Ay/Yıl) & Smart Reports (**DİLARA • ~45 sn**)
*(Tarayıcıda önce **Sales Reports**, sonra **Smart Reports** sekmesine tıkla)*
> "**Sales Reports** sekmesinde satış performansını **This Week (7 gün)**, **This Month (30 gün)**, **This Year (365 gün)** ve **All Time** dönemlerine göre ayırdık — sekmelere bastıkça kategori geliri, ödeme yöntemi, aylık trend, en çok satan ilaçlar ve personel performansı canlı güncelleniyor.
>
> Son olarak **Smart Reports** sekmesini gerçek eczacıların SQL kodu yazmayacağını düşünerek tasarladık: 21 SQL sorgumuzun tamamı burada 5 kategoride tek tıkla çalışan iş raporları halinde. Hangi rapora tıklarsak temiz tablo çıkıyor; isterseniz en alttaki **Technical Details** panelini açtığımızda arkada çalışan gerçek SQL sorgusunu da (örneğin `GROUP BY + HAVING` veya `NOT EXISTS` alt sorgularını) görebiliyoruz."

---

### Adım 5 — Kapanış (**ÖMER • ~15 sn**)
> "Özetle 11 normalize tablo, 4 View, 4 Trigger, 21 doğrulanmış SQL sorgusu, **17/17 geçen otomatik test**, teknik PDF rapor ve çalışan son ürün arayüzümüzle 20/20 teslim şartını eksiksiz tamamladık. Dinlediğiniz için teşekkür ederiz, sorularınız varsa yanıtlayabiliriz."

---

## 6. Hoca Soru Sorarsa — 1 Cümlelik Hızlı Cevaplar

| Hocanın Sorusu | Kim Cevaplasın? | Net 1 Cümlelik Cevap |
| :--- | :---: | :--- |
| **`Inventory` neden `Medicines`'tan ayrı?** | Ömer | Aynı ilacın farklı parti numarası (`batch_number`) ve farklı son kullanma tarihi (`expiry_date`) olabileceği için 1:N ayırdık; birleştirseydik veri tekrarı oluşurdu. |
| **EER'da neden Option 8A kullandınız?** | Ömer | Hem gereksiz `NULL` sütun oluşmuyor hem de `Prescriptions.pharmacist_id` sütununu sadece `Pharmacists` tablosuna FK bağlayıp teknisyenlerin reçete onaylamasını veritabanı seviyesinde engelleyebiliyoruz. |
| **3NF olduğunu nasıl kanıtlarsınız?** | Ömer | Tekrarlayan grup yok (1NF), bileşik anahtarlı `Prescription_Items`'ta kısmi bağımlılık yok (2NF), tedarikçi ve personel rol bilgileri ayrı tablolarda olduğu için geçişli bağımlılık yok (3NF ve BCNF). |
| **`Sale_Items`'ta neden `unit_price` var?** | Dilara | İleride ilaca zam geldiğinde geçmiş satış faturalarının tutarı bozulmasın diye satış anındaki fiyat saklanır. |
| **Trigger'lar hangi durumlarda devreye giriyor?** | Dilara | 4 trigger var: (1) süresi geçmiş veya yetersiz stok satışını engeller, (2) satışta stoktan düşer, (3) satış toplamını hesaplar, (4) iadede stoğu geri ekler. |
| **MySQL'de de çalışır mı?** | Dilara | Evet, sunumda kurulum gerektirmemesi için SQLite kullandık ama klasörde `InnoDB` ve `DELIMITER` trigger'lı tam `Database_MySQL.sql` dosyamız da hazır. |
