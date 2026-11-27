-- SQL Server 2019+. Run in a new, empty user database.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO
CREATE TABLE dbo.Ulkeler(UlkeID int IDENTITY PRIMARY KEY, Ad nvarchar(100) NOT NULL UNIQUE, Kod char(2) NOT NULL UNIQUE);
CREATE TABLE dbo.Sehirler(SehirID int IDENTITY PRIMARY KEY, UlkeID int NOT NULL REFERENCES dbo.Ulkeler, Ad nvarchar(100) NOT NULL, UNIQUE(UlkeID,Ad));
CREATE TABLE dbo.Musteriler(MusteriID int IDENTITY PRIMARY KEY, Ad nvarchar(150) NOT NULL, Email nvarchar(200) NOT NULL UNIQUE, IndirimOrani decimal(5,4) NOT NULL DEFAULT 0 CHECK(IndirimOrani BETWEEN 0 AND 1));
CREATE TABLE dbo.MusteriAdresleri(AdresID int IDENTITY PRIMARY KEY, MusteriID int NOT NULL REFERENCES dbo.Musteriler, SehirID int NOT NULL REFERENCES dbo.Sehirler, Adres nvarchar(300) NOT NULL, UNIQUE(MusteriID,AdresID));
CREATE TABLE dbo.Kategoriler(KategoriID int IDENTITY PRIMARY KEY, UstKategoriID int NULL REFERENCES dbo.Kategoriler, Ad nvarchar(100) NOT NULL, UNIQUE(UstKategoriID,Ad), CHECK(UstKategoriID<>KategoriID));
CREATE TABLE dbo.Markalar(MarkaID int IDENTITY PRIMARY KEY, Ad nvarchar(100) NOT NULL UNIQUE);
CREATE TABLE dbo.Urunler(UrunID int IDENTITY PRIMARY KEY, KategoriID int NOT NULL REFERENCES dbo.Kategoriler, MarkaID int NOT NULL REFERENCES dbo.Markalar, SKU varchar(30) NOT NULL UNIQUE, Ad nvarchar(150) NOT NULL, Fiyat decimal(19,2) NOT NULL CHECK(Fiyat>=0));
CREATE TABLE dbo.Tedarikciler(TedarikciID int IDENTITY PRIMARY KEY, Ad nvarchar(150) NOT NULL, VergiNo varchar(20) NOT NULL UNIQUE);
CREATE TABLE dbo.UrunTedarikci(UrunID int NOT NULL REFERENCES dbo.Urunler, TedarikciID int NOT NULL REFERENCES dbo.Tedarikciler, AlisFiyati decimal(19,2) NOT NULL CHECK(AlisFiyati>=0), PRIMARY KEY(UrunID,TedarikciID));
CREATE TABLE dbo.Depolar(DepoID int IDENTITY PRIMARY KEY, SehirID int NOT NULL REFERENCES dbo.Sehirler, Ad nvarchar(100) NOT NULL UNIQUE);
CREATE TABLE dbo.Stoklar(DepoID int NOT NULL REFERENCES dbo.Depolar, UrunID int NOT NULL REFERENCES dbo.Urunler, Miktar int NOT NULL DEFAULT 0 CHECK(Miktar>=0), PRIMARY KEY(DepoID,UrunID));
CREATE TABLE dbo.Departmanlar(DepartmanID int IDENTITY PRIMARY KEY, Ad nvarchar(100) NOT NULL UNIQUE);
CREATE TABLE dbo.Calisanlar(CalisanID int IDENTITY PRIMARY KEY, DepartmanID int NOT NULL REFERENCES dbo.Departmanlar, YoneticiID int NULL REFERENCES dbo.Calisanlar, Ad nvarchar(150) NOT NULL, SicilNo varchar(20) NOT NULL UNIQUE, CHECK(YoneticiID<>CalisanID));
CREATE TABLE dbo.Siparisler(SiparisID bigint IDENTITY PRIMARY KEY, MusteriID int NOT NULL REFERENCES dbo.Musteriler, AdresID int NOT NULL, DepoID int NOT NULL REFERENCES dbo.Depolar, CalisanID int NOT NULL REFERENCES dbo.Calisanlar, Tarih datetime2(0) NOT NULL DEFAULT SYSUTCDATETIME(), FOREIGN KEY(MusteriID,AdresID) REFERENCES dbo.MusteriAdresleri(MusteriID,AdresID));
CREATE TABLE dbo.SiparisDetaylari(SiparisDetayID bigint IDENTITY PRIMARY KEY, SiparisID bigint NOT NULL REFERENCES dbo.Siparisler, UrunID int NOT NULL REFERENCES dbo.Urunler, Miktar int NOT NULL CHECK(Miktar>0), BirimFiyat decimal(19,2) NOT NULL CHECK(BirimFiyat>=0), IndirimOrani decimal(5,4) NOT NULL DEFAULT 0 CHECK(IndirimOrani BETWEEN 0 AND 1), IadeEdilenMiktar int NOT NULL DEFAULT 0, CONSTRAINT CK_SiparisDetaylari_IadeMiktari CHECK(IadeEdilenMiktar BETWEEN 0 AND Miktar), UNIQUE(SiparisID,UrunID));
CREATE TABLE dbo.StokHareketleri(HareketID bigint IDENTITY PRIMARY KEY, DepoID int NOT NULL, UrunID int NOT NULL, SiparisDetayID bigint NULL REFERENCES dbo.SiparisDetaylari, Yon char(1) NOT NULL CHECK(Yon IN ('G','C')), Miktar int NOT NULL CHECK(Miktar>0), Tarih datetime2(0) NOT NULL DEFAULT SYSUTCDATETIME(), FOREIGN KEY(DepoID,UrunID) REFERENCES dbo.Stoklar(DepoID,UrunID));
CREATE TABLE dbo.Odemeler(OdemeID bigint IDENTITY PRIMARY KEY, SiparisID bigint NOT NULL REFERENCES dbo.Siparisler, Tutar decimal(19,2) NOT NULL CHECK(Tutar>0), Durum varchar(15) NOT NULL DEFAULT 'Bekliyor' CHECK(Durum IN ('Bekliyor','Onaylandi','Basarisiz')), Tarih datetime2(0) NOT NULL DEFAULT SYSUTCDATETIME());
CREATE TABLE dbo.Kargolar(KargoID bigint IDENTITY PRIMARY KEY, SiparisID bigint NOT NULL UNIQUE REFERENCES dbo.Siparisler, TakipNo varchar(50) NULL, Durum varchar(15) NOT NULL DEFAULT 'Hazirlaniyor' CHECK(Durum IN ('Hazirlaniyor','Gonderildi','TeslimEdildi')), GonderimTarihi datetime2(0) NULL, CHECK(Durum='Hazirlaniyor' OR (GonderimTarihi IS NOT NULL AND TakipNo IS NOT NULL)));
CREATE UNIQUE INDEX UX_Kargolar_TakipNo ON dbo.Kargolar(TakipNo) WHERE TakipNo IS NOT NULL;
CREATE TABLE dbo.Iadeler(IadeID bigint IDENTITY PRIMARY KEY, SiparisDetayID bigint NOT NULL REFERENCES dbo.SiparisDetaylari, Miktar int NOT NULL CHECK(Miktar>0), Tarih datetime2(0) NOT NULL DEFAULT SYSUTCDATETIME(), Neden nvarchar(200) NOT NULL);
CREATE TABLE dbo.FiyatGecmisi(FiyatGecmisID bigint IDENTITY PRIMARY KEY, UrunID int NOT NULL REFERENCES dbo.Urunler, EskiFiyat decimal(19,2) NOT NULL CHECK(EskiFiyat>=0), YeniFiyat decimal(19,2) NOT NULL CHECK(YeniFiyat>=0), Tarih datetime2(0) NOT NULL DEFAULT SYSUTCDATETIME(), Kullanici sysname NOT NULL DEFAULT ORIGINAL_LOGIN(), CHECK(EskiFiyat<>YeniFiyat));
CREATE INDEX IX_Siparisler_Tarih ON dbo.Siparisler(Tarih) INCLUDE(MusteriID,AdresID,CalisanID,DepoID);
CREATE INDEX IX_Detay_Urun ON dbo.SiparisDetaylari(UrunID,SiparisID) INCLUDE(Miktar,BirimFiyat,IndirimOrani);
CREATE INDEX IX_Odemeler_Siparis ON dbo.Odemeler(SiparisID,Durum) INCLUDE(Tutar);
CREATE INDEX IX_Iadeler_Detay ON dbo.Iadeler(SiparisDetayID,Tarih) INCLUDE(Miktar);
CREATE INDEX IX_Kategoriler_Ust ON dbo.Kategoriler(UstKategoriID);
CREATE INDEX IX_Hareket_DepotUrun ON dbo.StokHareketleri(DepoID,UrunID,Tarih);
CREATE INDEX IX_FiyatGecmisi_Urun ON dbo.FiyatGecmisi(UrunID,Tarih);
GO
CREATE TYPE dbo.SiparisUrunListesi AS TABLE(UrunID int NOT NULL PRIMARY KEY, Miktar int NOT NULL CHECK(Miktar>0));
GO
