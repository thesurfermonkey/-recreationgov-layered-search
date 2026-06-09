USE RecreationGov;
SET NOCOUNT ON;
GO
-- Supporting staging (small CSVs)
DROP TABLE IF EXISTS dbo.AddrStg;
CREATE TABLE dbo.AddrStg (FacilityAddressID nvarchar(20), FacilityID nvarchar(20), FacilityAddressType nvarchar(40),
    A1 nvarchar(200), A2 nvarchar(200), A3 nvarchar(200), City nvarchar(100), AddressStateCode nvarchar(10),
    PostalCode nvarchar(20), AddressCountryCode nvarchar(10), LastUpdatedDate nvarchar(40));
BULK INSERT dbo.AddrStg FROM 'C:\ProgramData\RecGov_Data\FacilityAddresses_API_v1.csv'
    WITH (FORMAT='CSV',FIELDQUOTE='"',FIRSTROW=2,ROWTERMINATOR='0x0a',CODEPAGE='65001',TABLOCK,MAXERRORS=2000);

DROP TABLE IF EXISTS dbo.ActStg;
CREATE TABLE dbo.ActStg (ActivityID nvarchar(20), ActivityParentID nvarchar(20), ActivityName nvarchar(120), ActivityLevel nvarchar(10));
BULK INSERT dbo.ActStg FROM 'C:\ProgramData\RecGov_Data\Activities_API_v1.csv'
    WITH (FORMAT='CSV',FIELDQUOTE='"',FIRSTROW=2,ROWTERMINATOR='0x0a',CODEPAGE='65001',TABLOCK,MAXERRORS=2000);

DROP TABLE IF EXISTS dbo.EntActStg;
CREATE TABLE dbo.EntActStg (ActivityID nvarchar(20), ActivityDescription nvarchar(max), ActivityFeeDescription nvarchar(max), EntityID nvarchar(20), EntityType nvarchar(40));
BULK INSERT dbo.EntActStg FROM 'C:\ProgramData\RecGov_Data\EntityActivities_API_v1.csv'
    WITH (FORMAT='CSV',FIELDQUOTE='"',FIRSTROW=2,ROWTERMINATOR='0x0a',CODEPAGE='65001',TABLOCK,MAXERRORS=2000);
GO
-- Pre-aggregate activities per facility
DROP TABLE IF EXISTS #facact;
SELECT TRY_CONVERT(int, ea.EntityID) AS FacilityID,
       STRING_AGG(CAST(an.ActivityName AS nvarchar(max)), ', ') AS ActivitiesText
INTO #facact
FROM dbo.EntActStg ea JOIN dbo.ActStg an ON an.ActivityID = ea.ActivityID
WHERE ea.EntityType = 'Facility' AND TRY_CONVERT(int, ea.EntityID) IS NOT NULL
GROUP BY TRY_CONVERT(int, ea.EntityID);
GO
-- Typed campgrounds table (3 vector columns, filled later)
DROP TABLE IF EXISTS dbo.Campgrounds;
CREATE TABLE dbo.Campgrounds (
    FacilityID      int NOT NULL CONSTRAINT PK_Campgrounds PRIMARY KEY CLUSTERED,
    Name            nvarchar(300),
    State           nvarchar(10),
    Latitude        decimal(10,6) NULL,
    Longitude       decimal(10,6) NULL,
    Reservable      bit NULL,
    StayLimit       nvarchar(120),
    FeeDesc         nvarchar(max),
    Description     nvarchar(max),
    Directions      nvarchar(max),
    AccessibilityText nvarchar(max),
    Keywords        nvarchar(max),
    ActivitiesText  nvarchar(max),
    DescriptionVec  vector(768) NULL,
    DirectionsVec   vector(768) NULL,
    ActivitiesVec   vector(768) NULL
);
INSERT INTO dbo.Campgrounds
    (FacilityID, Name, State, Latitude, Longitude, Reservable, StayLimit, FeeDesc, Description, Directions, AccessibilityText, Keywords, ActivitiesText)
SELECT TRY_CONVERT(int, f.FacilityID), f.FacilityName, st.AddressStateCode,
       TRY_CONVERT(decimal(10,6), NULLIF(f.FacilityLatitude,'')), TRY_CONVERT(decimal(10,6), NULLIF(f.FacilityLongitude,'')),
       CASE WHEN LOWER(LTRIM(RTRIM(f.Reservable))) IN ('true','1','yes') THEN 1
            WHEN LOWER(LTRIM(RTRIM(f.Reservable))) IN ('false','0','no') THEN 0 ELSE NULL END,
       f.StayLimit, f.FacilityUseFeeDescription, f.FacilityDescription, f.FacilityDirections,
       f.FacilityAccessibilityText, f.Keywords, fa.ActivitiesText
FROM dbo.FacilitiesStg f
OUTER APPLY (SELECT TOP 1 a.AddressStateCode FROM dbo.AddrStg a
             WHERE a.FacilityID = f.FacilityID AND a.AddressStateCode <> ''
             ORDER BY CASE WHEN a.FacilityAddressType='Physical' THEN 0 ELSE 1 END) st
LEFT JOIN #facact fa ON fa.FacilityID = TRY_CONVERT(int, f.FacilityID)
WHERE f.FacilityTypeDescription = 'Campground'
  AND f.FacilityDescription IS NOT NULL AND LEN(f.FacilityDescription) > 0
  AND TRY_CONVERT(int, f.FacilityID) IS NOT NULL;
GO
SELECT COUNT(*) AS campgrounds, COUNT(Directions) AS has_directions,
       COUNT(ActivitiesText) AS has_activities, COUNT(State) AS has_state FROM dbo.Campgrounds;
SELECT TOP (4) Name, State, LEFT(Description,55) AS descr, LEFT(ActivitiesText,45) AS activities
FROM dbo.Campgrounds WHERE State='CO' ORDER BY Name;
GO
