-- Run in disposable test DB after setup. Tests deliberately create one successful order.
SET NOCOUNT ON;
IF (SELECT COUNT(*) FROM dbo.Siparisler)<200 OR (SELECT COUNT(*) FROM dbo.SiparisDetaylari)<200 THROW 50100,N'Örnek veri yetersiz.',1;
DECLARE @u dbo.SiparisUrunListesi,@id bigint,@before int,@n bigint;
SELECT @before=Miktar FROM dbo.Stoklar WHERE DepoID=1 AND UrunID=1;
INSERT @u VALUES(1,2);
EXEC dbo.sp_SiparisOlustur 1,1,1,3,@u,@id OUTPUT;
IF @id IS NULL OR (SELECT Miktar FROM dbo.Stoklar WHERE DepoID=1 AND UrunID=1)<>@before-2 THROW 50101,N'Sipariş testi başarısız.',1;
SET @n=(SELECT COUNT(*) FROM dbo.Siparisler);
UPDATE @u SET Miktar=2147483647;
BEGIN TRY
 EXEC dbo.sp_SiparisOlustur 1,1,1,3,@u,@id OUTPUT;
 THROW 50102,N'Yetersiz stok kabul edildi.',1;
END TRY BEGIN CATCH IF ERROR_NUMBER()<>50005 THROW; END CATCH;
IF (SELECT COUNT(*) FROM dbo.Siparisler)<>@n OR @id IS NOT NULL THROW 50103,N'Rollback testi başarısız.',1;
DECLARE @f bigint=(SELECT COUNT(*) FROM dbo.FiyatGecmisi);
BEGIN TRAN;
UPDATE dbo.Urunler SET Fiyat=Fiyat+CASE WHEN UrunID=1 THEN 1 ELSE 0 END WHERE UrunID IN(1,2);
IF (SELECT COUNT(*) FROM dbo.FiyatGecmisi)<>@f+1 BEGIN ROLLBACK; THROW 50104,N'Fiyat testi başarısız.',1; END;
ROLLBACK;
DECLARE @det bigint=(SELECT MAX(SiparisDetayID) FROM dbo.SiparisDetaylari),@qty int;
SELECT @qty=Miktar FROM dbo.Stoklar WHERE DepoID=1 AND UrunID=1;
INSERT dbo.Iadeler(SiparisDetayID,Miktar,Neden) VALUES(@det,1,N'Test'),(@det,1,N'Test');
IF (SELECT Miktar FROM dbo.Stoklar WHERE DepoID=1 AND UrunID=1)<>@qty+2 THROW 50105,N'İade stok testi başarısız.',1;
BEGIN TRY
 INSERT dbo.Iadeler(SiparisDetayID,Miktar,Neden) VALUES(@det,1,N'Fazla iade testi');
 THROW 50106,N'Fazla iade kabul edildi.',1;
END TRY BEGIN CATCH IF ERROR_NUMBER()<>50011 THROW; END CATCH;
IF EXISTS(SELECT 1 FROM dbo.Stoklar s LEFT JOIN (SELECT DepoID,UrunID,SUM(CASE WHEN Yon='G' THEN CONVERT(bigint,Miktar) ELSE -CONVERT(bigint,Miktar) END) Bakiye FROM dbo.StokHareketleri GROUP BY DepoID,UrunID) h ON h.DepoID=s.DepoID AND h.UrunID=s.UrunID WHERE s.Miktar<>COALESCE(h.Bakiye,0)) THROW 50107,N'Stok hareketi mutabakat hatası.',1;
PRINT N'Temel testler başarılı.';
