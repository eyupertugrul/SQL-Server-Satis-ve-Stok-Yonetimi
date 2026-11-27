-- Run AFTER 03_sp.sql and 04_triggers.sql. Empty database only.
SET NOCOUNT ON;
INSERT dbo.Ulkeler(Ad,Kod) VALUES(N'Türkiye','TR');
INSERT dbo.Sehirler(UlkeID,Ad) VALUES(1,N'İstanbul'),(1,N'Ankara'),(1,N'İzmir');
INSERT dbo.Musteriler(Ad,Email,IndirimOrani) VALUES(N'Ada Market','ada@example.test',0),(N'Bora Ticaret','bora@example.test',.05),(N'Cem Dağıtım','cem@example.test',.10),(N'Deniz Market','deniz@example.test',.03),(N'Ege Ticaret','ege@example.test',0),(N'Fırat Market','firat@example.test',.08);
INSERT dbo.MusteriAdresleri(MusteriID,SehirID,Adres) SELECT MusteriID,1+(MusteriID-1)%3,CONCAT(N'Test adresi ',MusteriID) FROM dbo.Musteriler ORDER BY MusteriID;
INSERT dbo.Kategoriler(Ad) VALUES(N'Elektronik'),(N'Ev ve Yaşam');
INSERT dbo.Kategoriler(UstKategoriID,Ad) VALUES(1,N'Bilgisayar'),(1,N'Aksesuar'),(2,N'Mutfak'),(2,N'Temizlik');
INSERT dbo.Kategoriler(UstKategoriID,Ad) VALUES(3,N'Dizüstü');
INSERT dbo.Markalar(Ad) VALUES(N'Nova'),(N'Atlas');
INSERT dbo.Urunler(KategoriID,MarkaID,SKU,Ad,Fiyat) VALUES(7,1,'U01',N'Dizüstü bilgisayar',15000),(4,2,'U02',N'Fare',350),(4,1,'U03',N'Klavye',600),(5,2,'U04',N'Çaydanlık',450),(6,1,'U05',N'Temizlik seti',250),(5,1,'U06',N'Tencere',800);
INSERT dbo.Tedarikciler(Ad,VergiNo) VALUES(N'Örnek Elektronik','1000000001'),(N'Örnek Ev Ürünleri','1000000002');
INSERT dbo.UrunTedarikci SELECT UrunID,CASE WHEN UrunID<=3 THEN 1 ELSE 2 END,Fiyat*.65 FROM dbo.Urunler;
INSERT dbo.UrunTedarikci VALUES(2,2,240);
INSERT dbo.Depolar(SehirID,Ad) VALUES(1,N'Marmara Depo'),(2,N'İç Anadolu Depo'),(3,N'Ege Depo');
INSERT dbo.Stoklar SELECT DepoID,UrunID,10000 FROM dbo.Depolar CROSS JOIN dbo.Urunler;
INSERT dbo.StokHareketleri(DepoID,UrunID,Yon,Miktar,Tarih) SELECT DepoID,UrunID,'G',Miktar,DATEADD(month,-13,SYSUTCDATETIME()) FROM dbo.Stoklar;
INSERT dbo.Departmanlar(Ad) VALUES(N'Kurumsal Satış'),(N'Perakende Satış');
INSERT dbo.Calisanlar(DepartmanID,Ad,SicilNo) VALUES(1,N'Ali Yönetici','C01'),(2,N'Ayşe Yönetici','C02');
INSERT dbo.Calisanlar(DepartmanID,YoneticiID,Ad,SicilNo) VALUES(1,1,N'Can','C03'),(1,1,N'Derya','C04'),(1,1,N'Ece','C05'),(2,2,N'Fırat','C06'),(2,2,N'Gül','C07'),(2,2,N'Hakan','C08');
DECLARE @i int=0,@id bigint,@m int,@d int,@c int,@a int,@t datetime2(0),@total decimal(19,2),@base date=DATEFROMPARTS(YEAR(GETUTCDATE()),MONTH(GETUTCDATE()),1);
DECLARE @u dbo.SiparisUrunListesi;
WHILE @i<240
BEGIN
 SET @m=1+@i%6; SET @d=1+(@i/6)%3; SET @c=3+(@i/3)%6;
 SELECT @a=AdresID FROM dbo.MusteriAdresleri WHERE MusteriID=@m;
 SET @t=DATEADD(day,(@i/12)%20,DATEADD(month,-12+@i%12,@base));
 DELETE @u;
 INSERT @u VALUES(1+@i%3,1+@i%4),(4+(@i/5)%3,1+(@i/2)%3);
 EXEC dbo.sp_SiparisOlustur @m,@a,@d,@c,@u,@id OUTPUT;
 UPDATE dbo.Siparisler SET Tarih=@t WHERE SiparisID=@id;
 UPDATE h SET Tarih=@t FROM dbo.StokHareketleri h JOIN dbo.SiparisDetaylari sd ON sd.SiparisDetayID=h.SiparisDetayID WHERE sd.SiparisID=@id;
 SELECT @total=SUM(ROUND(Miktar*BirimFiyat*(1-IndirimOrani),2)) FROM dbo.SiparisDetaylari WHERE SiparisID=@id;
 INSERT dbo.Odemeler(SiparisID,Tutar,Durum,Tarih) VALUES(@id,CASE WHEN @i%5=0 THEN ROUND(@total/2,2) ELSE @total END,'Onaylandi',@t);
 INSERT dbo.Kargolar(SiparisID,TakipNo,Durum,GonderimTarihi) VALUES(@id,CASE WHEN @i%7<>0 THEN CONCAT('TR-',@id) END,CASE WHEN @i%7=0 THEN 'Hazirlaniyor' ELSE 'Gonderildi' END,CASE WHEN @i%7<>0 THEN DATEADD(day,1,@t) END);
 IF @i%9=0 INSERT dbo.Iadeler(SiparisDetayID,Miktar,Tarih,Neden) SELECT TOP(1) SiparisDetayID,1,DATEADD(day,2,@t),N'Örnek müşteri iadesi' FROM dbo.SiparisDetaylari WHERE SiparisID=@id ORDER BY SiparisDetayID;
 SET @i+=1;
END;
UPDATE dbo.Urunler SET Fiyat=Fiyat+25 WHERE UrunID IN (2,4);
