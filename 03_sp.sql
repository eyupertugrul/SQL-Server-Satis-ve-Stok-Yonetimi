CREATE OR ALTER PROCEDURE dbo.sp_SiparisOlustur
 @MusteriID int, @AdresID int, @DepoID int, @CalisanID int,
 @Urunler dbo.SiparisUrunListesi READONLY, @SiparisID bigint OUTPUT
AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 SET @SiparisID=NULL;
 IF @@TRANCOUNT<>0 THROW 50000,N'Prosedür bağımsız transaction gerektirir.',1;
 BEGIN TRY
 BEGIN TRAN;
 DECLARE @Indirim decimal(5,4), @Eksik nvarchar(max), @Mesaj nvarchar(2048), @YeniID bigint;
 SELECT @Indirim=IndirimOrani FROM dbo.Musteriler WHERE MusteriID=@MusteriID;
 IF NOT EXISTS(SELECT 1 FROM dbo.Depolar WHERE DepoID=@DepoID) THROW 50007,N'Depo bulunamadı.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.Calisanlar WHERE CalisanID=@CalisanID) THROW 50008,N'Çalışan bulunamadı.',1;
 IF @Indirim IS NULL THROW 50001,N'Müşteri bulunamadı.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.MusteriAdresleri WHERE MusteriID=@MusteriID AND AdresID=@AdresID) THROW 50002,N'Adres müşteriye ait değil.',1;
 IF NOT EXISTS(SELECT 1 FROM @Urunler) THROW 50003,N'Ürün listesi boş.',1;
 -- Depo bazında siparişleri serileştir; stok satırlarını commit sonuna kadar kilitle.
 DECLARE @Kilit int, @Kaynak nvarchar(255)=CONCAT('SiparisDepo:',@DepoID);
 EXEC @Kilit=sys.sp_getapplock @Resource=@Kaynak,@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
 IF @Kilit<0 THROW 50004,N'Depo kilidi alınamadı; tekrar deneyin.',1;
 SELECT @Eksik=STRING_AGG(CONVERT(nvarchar(max),CONCAT('Ürün ',l.UrunID,': istenen ',l.Miktar,', mevcut ',COALESCE(s.Miktar,0))),N'; ')
 FROM @Urunler l LEFT JOIN dbo.Stoklar s WITH(UPDLOCK,HOLDLOCK) ON s.DepoID=@DepoID AND s.UrunID=l.UrunID
 WHERE s.UrunID IS NULL OR s.Miktar<l.Miktar;
 IF @Eksik IS NOT NULL BEGIN SET @Mesaj=LEFT(CONCAT(N'Yetersiz stok: ',@Eksik),2048); THROW 50005,@Mesaj,1; END;
 INSERT dbo.Siparisler(MusteriID,AdresID,DepoID,CalisanID) VALUES(@MusteriID,@AdresID,@DepoID,@CalisanID);
 SET @YeniID=CONVERT(bigint,SCOPE_IDENTITY());
 INSERT dbo.SiparisDetaylari(SiparisID,UrunID,Miktar,BirimFiyat,IndirimOrani)
 SELECT @YeniID,l.UrunID,l.Miktar,u.Fiyat,@Indirim FROM @Urunler l JOIN dbo.Urunler u ON u.UrunID=l.UrunID;
 UPDATE s SET Miktar=s.Miktar-l.Miktar FROM dbo.Stoklar s JOIN @Urunler l ON l.UrunID=s.UrunID WHERE s.DepoID=@DepoID AND s.Miktar>=l.Miktar;
 DECLARE @Satir int=@@ROWCOUNT;
 IF @Satir<>(SELECT COUNT(*) FROM @Urunler) THROW 50006,N'Stok güncellemesi eksik.',1;
 INSERT dbo.StokHareketleri(DepoID,UrunID,SiparisDetayID,Yon,Miktar)
 SELECT @DepoID,UrunID,SiparisDetayID,'C',Miktar FROM dbo.SiparisDetaylari WHERE SiparisID=@YeniID;
 COMMIT; SET @SiparisID=@YeniID;
 END TRY
 BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 SET @SiparisID=NULL; THROW;
 END CATCH
END;
GO
