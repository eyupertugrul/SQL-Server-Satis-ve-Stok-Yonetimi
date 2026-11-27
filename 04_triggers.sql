CREATE OR ALTER TRIGGER dbo.trg_Urunler_FiyatDegisim ON dbo.Urunler AFTER UPDATE AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.FiyatGecmisi(UrunID,EskiFiyat,YeniFiyat,Tarih,Kullanici)
 SELECT i.UrunID,d.Fiyat,i.Fiyat,SYSUTCDATETIME(),ORIGINAL_LOGIN() FROM inserted i JOIN deleted d ON d.UrunID=i.UrunID WHERE i.Fiyat<>d.Fiyat;
END;
GO
CREATE OR ALTER TRIGGER dbo.trg_Iadeler_StokIade ON dbo.Iadeler AFTER INSERT AS
BEGIN
 SET NOCOUNT ON;
 -- Atomik koşullu güncelleme: eşzamanlı iadeler aynı detay satırında serileşir.
 DECLARE @Toplam TABLE(SiparisDetayID bigint PRIMARY KEY,Miktar bigint NOT NULL);
 INSERT @Toplam SELECT SiparisDetayID,SUM(CONVERT(bigint,Miktar)) FROM inserted GROUP BY SiparisDetayID;
 UPDATE d SET IadeEdilenMiktar=d.IadeEdilenMiktar+t.Miktar
 FROM dbo.SiparisDetaylari d JOIN @Toplam t ON t.SiparisDetayID=d.SiparisDetayID
 WHERE t.Miktar<=d.Miktar-d.IadeEdilenMiktar;
 DECLARE @N int=@@ROWCOUNT;
 IF @N<>(SELECT COUNT(*) FROM @Toplam) THROW 50011,N'İade toplamı satılan miktarı aşıyor.',1;
 ;WITH G AS(SELECT s.DepoID,d.UrunID,SUM(CONVERT(bigint,i.Miktar)) Miktar FROM inserted i JOIN dbo.SiparisDetaylari d ON d.SiparisDetayID=i.SiparisDetayID JOIN dbo.Siparisler s ON s.SiparisID=d.SiparisID GROUP BY s.DepoID,d.UrunID)
 UPDATE st SET Miktar=st.Miktar+G.Miktar FROM dbo.Stoklar st JOIN G ON G.DepoID=st.DepoID AND G.UrunID=st.UrunID;
 INSERT dbo.StokHareketleri(DepoID,UrunID,SiparisDetayID,Yon,Miktar,Tarih)
 SELECT s.DepoID,d.UrunID,d.SiparisDetayID,'G',i.Miktar,i.Tarih FROM inserted i JOIN dbo.SiparisDetaylari d ON d.SiparisDetayID=i.SiparisDetayID JOIN dbo.Siparisler s ON s.SiparisID=d.SiparisID;
END;
GO
-- İade kayıtları muhasebe olaylarıdır; doğrudan silme/değiştirme yasak.
CREATE OR ALTER TRIGGER dbo.trg_Iadeler_DegistirmeEngeli ON dbo.Iadeler AFTER UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM deleted) THROW 50012,N'İade kayıtları değiştirilemez veya silinemez.',1;
END;
GO
