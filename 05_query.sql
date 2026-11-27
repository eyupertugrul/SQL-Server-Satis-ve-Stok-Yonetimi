-- Son 12 tamamlanmış takvim ayı; şehir = teslimat adresi.
DECLARE @Bitis date=DATEFROMPARTS(YEAR(GETUTCDATE()),MONTH(GETUTCDATE()),1), @Baslangic date;
SET @Baslangic=DATEADD(month,-12,@Bitis);
;WITH Agac AS (
 SELECT KategoriID,KategoriID AnaID FROM dbo.Kategoriler WHERE UstKategoriID IS NULL
 UNION ALL SELECT k.KategoriID,a.AnaID FROM dbo.Kategoriler k JOIN Agac a ON k.UstKategoriID=a.KategoriID
), Aylar AS (
 SELECT @Baslangic Ay UNION ALL SELECT DATEADD(month,1,Ay) FROM Aylar WHERE DATEADD(month,1,Ay)<@Bitis
), Iade AS (
 SELECT SiparisDetayID,SUM(CONVERT(bigint,Miktar)) Miktar FROM dbo.Iadeler WHERE Tarih<@Bitis GROUP BY SiparisDetayID
), Odeme AS (
 SELECT SiparisID,SUM(CASE WHEN Durum='Onaylandi' AND Tarih<@Bitis THEN Tutar ELSE 0 END) Odenen FROM dbo.Odemeler GROUP BY SiparisID
), SiparisTutar AS (
 SELECT SiparisID,SUM(ROUND(Miktar*BirimFiyat*(1-IndirimOrani),2)) Tutar FROM dbo.SiparisDetaylari GROUP BY SiparisID
), Satir AS (
 SELECT s.SiparisID,s.MusteriID,s.CalisanID,ma.SehirID,a.AnaID,d.UrunID,DATEFROMPARTS(YEAR(s.Tarih),MONTH(s.Tarih),1) Ay,
 d.Miktar-COALESCE(i.Miktar,0) NetAdet,
 ROUND(d.Miktar*d.BirimFiyat*(1-d.IndirimOrani),2) Brut,
 ROUND(d.Miktar*d.BirimFiyat*(1-d.IndirimOrani),2)-ROUND(COALESCE(i.Miktar,0)*d.BirimFiyat*(1-d.IndirimOrani),2) Net,
 CASE WHEN COALESCE(o.Odenen,0)<st.Tutar THEN 1 ELSE 0 END EksikOdeme,
 CASE WHEN k.GonderimTarihi IS NULL OR k.GonderimTarihi>=@Bitis OR k.Durum='Hazirlaniyor' THEN 1 ELSE 0 END EksikKargo
 FROM dbo.Siparisler s JOIN dbo.MusteriAdresleri ma ON ma.AdresID=s.AdresID JOIN dbo.SiparisDetaylari d ON d.SiparisID=s.SiparisID
 JOIN dbo.Urunler u ON u.UrunID=d.UrunID JOIN Agac a ON a.KategoriID=u.KategoriID JOIN SiparisTutar st ON st.SiparisID=s.SiparisID
 LEFT JOIN Iade i ON i.SiparisDetayID=d.SiparisDetayID LEFT JOIN Odeme o ON o.SiparisID=s.SiparisID LEFT JOIN dbo.Kargolar k ON k.SiparisID=s.SiparisID
 WHERE s.Tarih>=@Baslangic AND s.Tarih<@Bitis
), Ozet AS (
 SELECT AnaID,SehirID,Ay,SUM(Brut) Brut,SUM(Net) Net,COUNT(DISTINCT MusteriID) Musteri,
 SUM(Brut)/NULLIF(COUNT(DISTINCT SiparisID),0) Sepet,
 COUNT(DISTINCT CASE WHEN EksikOdeme=1 THEN SiparisID END) EksikOdeme,
 COUNT(DISTINCT CASE WHEN EksikKargo=1 THEN SiparisID END) EksikKargo FROM Satir GROUP BY AnaID,SehirID,Ay
), UrunSira AS (
 SELECT AnaID,UrunID,SUM(NetAdet) Adet,ROW_NUMBER() OVER(PARTITION BY AnaID ORDER BY SUM(NetAdet) DESC,UrunID) Sira FROM Satir GROUP BY AnaID,UrunID
), Izgara AS (
 SELECT k.KategoriID AnaID,s.SehirID,a.Ay,COALESCE(o.Brut,0) Brut,COALESCE(o.Net,0) Net,COALESCE(o.Musteri,0) Musteri,COALESCE(o.Sepet,0) Sepet,COALESCE(o.EksikOdeme,0) EksikOdeme,COALESCE(o.EksikKargo,0) EksikKargo
 FROM dbo.Kategoriler k CROSS JOIN dbo.Sehirler s CROSS JOIN Aylar a LEFT JOIN Ozet o ON o.AnaID=k.KategoriID AND o.SehirID=s.SehirID AND o.Ay=a.Ay WHERE k.UstKategoriID IS NULL
), Onceki AS (
 SELECT *,LAG(Net) OVER(PARTITION BY AnaID,SehirID ORDER BY Ay) OncekiNet FROM Izgara
), CalisanToplam AS (
 SELECT c.DepartmanID,c.CalisanID,c.Ad,c.YoneticiID,COALESCE(SUM(s.Net),0) Net FROM dbo.Calisanlar c LEFT JOIN Satir s ON s.CalisanID=c.CalisanID GROUP BY c.DepartmanID,c.CalisanID,c.Ad,c.YoneticiID
), CalisanSira AS (
 SELECT *,ROW_NUMBER() OVER(PARTITION BY DepartmanID ORDER BY Net DESC,CalisanID) Sira FROM CalisanToplam
)
-- Tek SQL ifadesinde iki farklı rapor grani: çalışan satırları UNION ALL ile ayrılır.
SELECT N'Kategori/Şehir/Ay' Rapor,k.Ad AnaKategori,se.Ad Sehir,o.Ay,CAST(o.Brut AS decimal(28,2)) BrutCiro,CAST(o.Net AS decimal(28,2)) NetCiro,o.Musteri TekilMusteri,CAST(o.Sepet AS decimal(28,2)) OrtalamaSepet,
 CAST(100.0*(o.Net-o.OncekiNet)/NULLIF(o.OncekiNet,0) AS decimal(28,2)) DegisimYuzde,u.Ad EnCokSatanUrun,o.EksikOdeme,o.EksikKargo,
 CAST(NULL AS nvarchar(100)) Departman,CAST(NULL AS nvarchar(150)) Calisan,CAST(NULL AS nvarchar(150)) Yonetici,CAST(NULL AS bigint) CalisanSirasi
FROM Onceki o JOIN dbo.Kategoriler k ON k.KategoriID=o.AnaID JOIN dbo.Sehirler se ON se.SehirID=o.SehirID LEFT JOIN UrunSira us ON us.AnaID=o.AnaID AND us.Sira=1 LEFT JOIN dbo.Urunler u ON u.UrunID=us.UrunID
UNION ALL
SELECT N'Departman İlk 3',NULL,NULL,NULL,NULL,CAST(c.Net AS decimal(28,2)),NULL,NULL,NULL,NULL,NULL,NULL,d.Ad,c.Ad,y.Ad,c.Sira
FROM CalisanSira c JOIN dbo.Departmanlar d ON d.DepartmanID=c.DepartmanID LEFT JOIN dbo.Calisanlar y ON y.CalisanID=c.YoneticiID WHERE c.Sira<=3
ORDER BY Rapor,AnaKategori,Sehir,Ay,Departman,CalisanSirasi OPTION(MAXRECURSION 32767);
